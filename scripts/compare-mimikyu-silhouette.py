#!/usr/bin/env python3
"""Compare a manual reference tracing with the exported native contours using one fixed registration."""
import argparse,json
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw,ImageFont
ROOT=Path(__file__).resolve().parents[1]
SIZE=(514,500);SS=4

def sample(path):
    out=[];point=np.zeros(2)
    for op,*v in path:
        q=np.asarray(v,dtype=float).reshape(-1,2)
        if op in ('M','L'):point=q[0];out.append(point.copy())
        elif op in ('C','Q'):
            start=point.copy()
            for t in np.linspace(0,1,101)[1:]:
                u=1-t
                out.append(u**3*start+3*u*u*t*q[0]+3*u*t*t*q[1]+t**3*q[2] if op=='C' else u*u*start+2*u*t*q[0]+t*t*q[1])
            point=q[-1]
    return np.asarray(out)

def mask(paths,transform=lambda p:p,scale=1):
    im=Image.new('L',(SIZE[0]*SS,SIZE[1]*SS));d=ImageDraw.Draw(im)
    for path,stroke in paths:
        xy=[tuple(p) for p in transform(sample(path))*SS]
        d.polygon(xy,fill=255)
        if stroke:d.line(xy+[xy[0]],fill=255,width=max(1,round(stroke*scale*SS)),joint='curve')
    return np.asarray(im.resize(SIZE,Image.Resampling.LANCZOS))>127

def groups(data,reference=False):
    if reference:parts={n:mask([(p,0)]) for n,p in data['paths'].items()}
    else:
        a=REF['alignment'];scale=(a['referenceHemY']-a['referenceTopY'])/(a['artHemY']-a['artTopY'])
        shift=np.array([a['referenceAxisX']-a['artAxisX']*scale,a['referenceTopY']-a['artTopY']*scale])
        parts={p['name']:mask([(p['path'],p['stroke'])],lambda q:q*scale+shift,scale) for p in data['paths']}
    head=parts['head']|parts['leftEar']|parts['rightEar'];body=parts['body'];tail=parts['tail']
    return {'head':head,'body':body,'tail':tail,'whole':head|body|tail,
            'visibleBody':body&~head,'visibleTail':tail&~(body|head)}

def iou(a,b):return round(float((a&b).sum()/max(1,(a|b).sum())),4)
def overlay(ref,current=None):
    pixels=np.full((SIZE[1],SIZE[0],3),[246,247,250],dtype=np.uint8)
    if current is None:pixels[ref]=[36,40,48]
    else:
        pixels[ref&current]=[42,48,59];pixels[ref&~current]=[58,160,214];pixels[current&~ref]=[231,103,112]
    return Image.fromarray(pixels)

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--before',type=Path,default=ROOT/'assets/references/mimikyu-before-contour.json')
    p.add_argument('--after',type=Path,required=True);p.add_argument('--output',type=Path,required=True)
    p.add_argument('--check',action='store_true',help='Fail when native contours drift from the manual reference tracing.');args=p.parse_args()
    REF=json.loads((ROOT/'assets/references/mimikyu-reference-contours.json').read_text())
    ref=groups(REF,True);before=groups(json.loads(args.before.read_text()));after=groups(json.loads(args.after.read_text()))
    args.output.mkdir(parents=True,exist_ok=True)
    metrics={'method':REF['description'],'alignment':REF['alignment'],
             'before':{k:iou(ref[k],before[k]) for k in ref},'after':{k:iou(ref[k],after[k]) for k in ref}}
    (args.output/'metrics.json').write_text(json.dumps(metrics,ensure_ascii=False,indent=2)+'\n')
    font='/System/Library/Fonts/STHeiti Light.ttc';title=ImageFont.truetype(font,27);small=ImageFont.truetype(font,18)
    sheet=Image.new('RGB',(1632,650),'#F6F7FA');d=ImageDraw.Draw(sheet)
    d.text((20,14),'谜拟丘 · 参考剪影对比',font=title,fill='#26303C')
    d.text((20,55),'参考为人工描摹；保留歪头，统一等比对齐。只比较布偶、耳朵及木尾巴，省略姿态黑手与细脚。',font=small,fill='#586374')
    for i,(label,image) in enumerate([('参考轮廓描摹',overlay(ref['whole'])),('优化前叠加',overlay(ref['whole'],before['whole'])),('优化后叠加',overlay(ref['whole'],after['whole']))]):
        x=14+i*544;sheet.paste(image,(x,103));d.text((x+14,82),label,font=small,fill='#26303C')
    d.text((20,617),'深色：重合  蓝色：参考多出的部分  红色：皮肤多出的部分。指标只相对于手工描摹轮廓。',font=small,fill='#586374')
    sheet.save(args.output/'mimikyu-silhouette-comparison.png')
    detail=Image.new('RGB',(1100,1230),'#F6F7FA');dd=ImageDraw.Draw(detail)
    dd.text((20,12),'头部、布身、木尾巴 · 分别核对',font=title,fill='#26303C')
    labels={'head':'头部（含耳朵）','body':'布身与下摆','tail':'木尾巴'}
    for row,key in enumerate(['head','body','tail']):
        union=ref[key]|before[key]|after[key];ys,xs=np.where(union)
        box=(max(0,int(xs.min())-15),max(0,int(ys.min())-15),min(514,int(xs.max())+16),min(500,int(ys.max())+16))
        y=62+row*384
        dd.text((20,y),labels[key]+f"   IoU {metrics['before'][key]:.3f} → {metrics['after'][key]:.3f}",font=small,fill='#26303C')
        for col,data in enumerate([before,after]):
            panel=overlay(ref[key],data[key]).crop(box);panel.thumbnail((500,330),Image.Resampling.LANCZOS)
            x=20+col*540;detail.paste(panel,(x+(500-panel.width)//2,y+30));dd.text((x,y+356),'优化前' if col==0 else '优化后',font=small,fill='#586374')
    detail.save(args.output/'mimikyu-part-contours.png')
    for key in ['head','body','tail','whole']:
        Image.fromarray(np.uint8(ref[key])*255).save(args.output/f'reference-{key}-mask.png')
    print(json.dumps(metrics,ensure_ascii=False,indent=2))

    if args.check:
        limits={'head':0.94,'body':0.94,'tail':0.90,'whole':0.94}
        failures=[f'{key}: {metrics["after"][key]} < {limit}' for key,limit in limits.items() if metrics['after'][key]<limit]
        if failures:raise SystemExit('Reference contour check failed: '+', '.join(failures))
        print('PASS: head/ears, cloth and wooden tail match the fixed manual-reference contour thresholds')
