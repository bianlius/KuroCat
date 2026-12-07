#!/usr/bin/env python3
"""Compare traced eye footprints at the fixed registration used for the approved Mimikyu silhouette."""
import argparse,json,math
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw,ImageFont
ROOT=Path(__file__).resolve().parents[1];SIZE=(514,500);SS=4
KEYS=['paintedLeft','paintedRight','realLeft','realRight']

def registration():
    a=json.loads((ROOT/'assets/references/mimikyu-reference-contours.json').read_text())['alignment']
    scale=(a['referenceHemY']-a['referenceTopY'])/(a['artHemY']-a['artTopY'])
    return scale,np.array([a['referenceAxisX']-a['artAxisX']*scale,a['referenceTopY']-a['artTopY']*scale])

def subpaths(path):
    result=[];points=[];point=np.zeros(2)
    for op,*v in path:
        q=np.asarray(v,dtype=float).reshape(-1,2)
        if op=='M':
            if points:result.append((np.asarray(points),False))
            point=q[0];points=[point.copy()]
        elif op=='L':point=q[0];points.append(point.copy())
        elif op in ('C','Q'):
            start=point.copy()
            for t in np.linspace(0,1,101)[1:]:
                u=1-t;points.append(u**3*start+3*u*u*t*q[0]+3*u*t*t*q[1]+t**3*q[2] if op=='C' else u*u*start+2*u*t*q[0]+t*t*q[1])
            point=q[-1]
        elif op=='Z':
            if points:result.append((np.asarray(points),True));points=[]
    if points:result.append((np.asarray(points),False))
    return result

def hull(points):
    pts=sorted(set(map(tuple,points)))
    def cross(o,a,b):return (a[0]-o[0])*(b[1]-o[1])-(a[1]-o[1])*(b[0]-o[0])
    lower=[];upper=[]
    for p in pts:
        while len(lower)>=2 and cross(lower[-2],lower[-1],p)<=0:lower.pop()
        lower.append(p)
    for p in reversed(pts):
        while len(upper)>=2 and cross(upper[-2],upper[-1],p)<=0:upper.pop()
        upper.append(p)
    return lower[:-1]+upper[:-1]

def high_mask(path,stroke=0,envelope=False,native=False):
    scale,shift=registration() if native else (1,np.zeros(2))
    im=Image.new('L',(SIZE[0]*SS,SIZE[1]*SS));d=ImageDraw.Draw(im)
    for points,closed in subpaths(path):
        xy=[tuple(q) for q in (points*scale+shift)*SS]
        if stroke:
            width=max(1,round(stroke*scale*SS));radius=(width-1)*.5
            d.line(xy+([xy[0]] if closed else []),fill=255,width=width,joint='curve')
            for x,y in [xy[0],xy[-1]]:d.ellipse((x-radius,y-radius,x+radius,y+radius),fill=255)
        else:d.polygon(xy,fill=255)
    if envelope:
        ys,xs=np.where(np.asarray(im)>127)
        out=Image.new('L',im.size);ImageDraw.Draw(out).polygon(hull(np.column_stack((xs,ys))),fill=255);im=out
    return np.asarray(im)>127

def small(mask):return np.asarray(Image.fromarray(np.uint8(mask)*255).resize(SIZE,Image.Resampling.LANCZOS))>127

def masks(data,reference=False):
    if reference:
        paths=dict(data['paths'])
        for key,rule in data.get('approvedAdjustments',{}).items():
            source=rule['shapeFrom']
            delta=(center(high_mask(paths[key]))-center(high_mask(paths[source])))/SS if rule['preserveCenter'] else np.zeros(2)
            paths[key]=[[op,*[v+delta[i%2] for i,v in enumerate(values)]] for op,*values in paths[source]]
        return {k:small(high_mask(paths[k],envelope=k.startswith('painted'))) for k in KEYS}
    return {p['name']:small(high_mask(p['path'],p['stroke'],p['envelope'],True)) for p in data['paths']}

def center(mask):
    y,x=np.where(mask);return np.array([x.mean(),y.mean()])

def report(ref,skin):
    out={}
    for k in KEYS:
        a,b=ref[k],skin[k];ca,cb=center(a),center(b)
        y,x=np.where(b)
        out[k]={'iou':round(float((a&b).sum()/max(1,(a|b).sum())),4),'referenceCenter':ca.round(3).tolist(),
                'nativeCenter':cb.round(3).tolist(),'centerDistance':round(float(np.linalg.norm(ca-cb)),3),
                'nativeBounds':[int(x.min()),int(y.min()),int(x.max()+1),int(y.max()+1)]}
    return out

def overlay(ref,skin=None,context=None):
    rgb=np.full((SIZE[1],SIZE[0],3),[247,248,250],np.uint8)
    if context is not None:rgb[context]=[230,233,238]
    if skin is None:rgb[ref]=[35,40,48]
    else:rgb[ref&skin]=[35,40,48];rgb[ref&~skin]=[56,159,216];rgb[skin&~ref]=[232,105,115]
    return Image.fromarray(rgb)

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--before',type=Path,default=ROOT/'assets/references/mimikyu-eyes-before.json')
    p.add_argument('--after',type=Path,required=True);p.add_argument('--output',type=Path,required=True);p.add_argument('--check',action='store_true');args=p.parse_args()
    reference=json.loads((ROOT/'assets/references/mimikyu-eye-contours.json').read_text())
    ref=masks(reference,True);before=masks(json.loads(args.before.read_text()));after=masks(json.loads(args.after.read_text()))
    metrics={'method':reference['description'],'registration':'Same fixed uniform transform as the whole-body reference; eyes are never independently aligned during comparison.',
             'approvedAdjustments':reference.get('approvedAdjustments',{}),
             'before':report(ref,before),'after':report(ref,after)}
    for key in ['before','after']:
        for pair in [('paintedLeft','paintedRight'),('realLeft','realRight')]:
            vector=np.array(metrics[key][pair[1]]['nativeCenter'])-np.array(metrics[key][pair[0]]['nativeCenter'])
            expected=center(ref[pair[1]])-center(ref[pair[0]])
            metrics[key][pair[0]+'Pair']={'eyeLineDegrees':round(math.degrees(math.atan2(vector[1],vector[0])),3),
                'referenceDegrees':round(math.degrees(math.atan2(expected[1],expected[0])),3),'centerSpacing':round(float(np.linalg.norm(vector)),3),'referenceSpacing':round(float(np.linalg.norm(expected)),3)}
    args.output.mkdir(parents=True,exist_ok=True);(args.output/'metrics.json').write_text(json.dumps(metrics,ensure_ascii=False,indent=2)+'\n')
    contours=json.loads((ROOT/'assets/references/mimikyu-reference-contours.json').read_text())['paths']
    context=np.zeros((SIZE[1],SIZE[0]),bool)
    for path in contours.values():context|=small(high_mask(path))
    font='/System/Library/Fonts/STHeiti Light.ttc';title=ImageFont.truetype(font,27);text=ImageFont.truetype(font,18)
    sheet=Image.new('RGB',(1632,650),'#F7F8FA');d=ImageDraw.Draw(sheet)
    d.text((20,12),'谜拟丘 · 眼睛剪影对齐',font=title,fill='#26303C')
    d.text((20,53),'参考眼形为手工描摹；布身左眼按用户要求沿用右眼尺寸并保留中心。涂鸦眼比较笔画外包轮廓，固定头身对齐。',font=text,fill='#586374')
    combined=lambda data:np.logical_or.reduce(list(data.values()))
    for i,(label,data) in enumerate([('参考眼形（含用户尺寸调整）',None),('调整前叠加',before),('调整后叠加',after)]):
        x=14+i*544;d.text((x+15,81),label,font=text,fill='#26303C');sheet.paste(overlay(combined(ref),combined(data) if data is not None else None,context),(x,104))
    d.text((20,617),'深色：重合   蓝色：目标多出的部分   红色：皮肤多出的部分；指标相对于描摹轮廓及明确的用户尺寸调整。',font=text,fill='#586374')
    sheet.save(args.output/'mimikyu-eyes-comparison.png')
    detail=Image.new('RGB',(1100,1050),'#F7F8FA');dd=ImageDraw.Draw(detail);labels=['脸部左眼','脸部右眼','布身左眼','布身右眼']
    dd.text((20,12),'四只眼睛 · 原位置放大叠加',font=title,fill='#26303C')
    for row,(key,label) in enumerate(zip(KEYS,labels)):
        y=60+row*244;dd.text((20,y),label+f"  IoU {metrics['before'][key]['iou']:.3f} → {metrics['after'][key]['iou']:.3f}",font=text,fill='#26303C')
        yy,xx=np.where(ref[key]|before[key]|after[key]);box=(int(xx.min())-8,int(yy.min())-8,int(xx.max())+9,int(yy.max())+9)
        for col,data in enumerate([before,after]):
            im=overlay(ref[key],data[key],context).crop(box);im.thumbnail((470,185),Image.Resampling.LANCZOS)
            factor=min(470/im.width,185/im.height);im=im.resize((round(im.width*factor),round(im.height*factor)),Image.Resampling.NEAREST)
            x=20+540*col;detail.paste(im,(x+(500-im.width)//2,y+28));dd.text((x,y+217),'调整前' if col==0 else '调整后',font=text,fill='#586374')
    detail.save(args.output/'mimikyu-eye-details.png')
    print(json.dumps(metrics,ensure_ascii=False,indent=2))
    if args.check:
        for k in KEYS:
            limit=.88 if k.startswith('painted') else .94
            if metrics['after'][k]['iou']<limit or metrics['after'][k]['centerDistance']>1.5:raise SystemExit(f'Eye contour drift: {k}')
        print('PASS: all four native eye footprints match the fixed reference and approved size adjustments')
