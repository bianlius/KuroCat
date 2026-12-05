// Export the actual native cloth/head/wood contours. Pose-dependent shadow hands are omitted.
#include "../../shared/MimikyuScene.hpp"
#include <iomanip>
#include <iostream>
using namespace kuromimikyu;
int main() {
    const Pose p(State{});bool first=true;
    std::cout<<std::setprecision(9)<<"{\"axisX\":"<<kurorig::MimikyuArtCenterX<<",\"topY\":8,\"hemY\":260,\"paths\":[";
    auto emit=[&](const char* name,const Path& path,Matrix m,float stroke) {
        if(!first)std::cout<<',';first=false;
        std::cout<<"{\"name\":\""<<name<<"\",\"stroke\":"<<stroke<<",\"path\":[";
        bool start=true;
        for(const auto& cmd:path) {
            if(!start)std::cout<<',';start=false;std::cout<<"[\""<<cmd.op<<'"';
            const int points=cmd.op=='C'?3:cmd.op=='Q'?2:cmd.op=='Z'?0:1;
            for(int i=0;i<points;++i){const auto q=m.map({cmd.v[i*2],cmd.v[i*2+1]});std::cout<<','<<q.x<<','<<q.y;}
            std::cout<<']';
        }
        std::cout<<"]}";
    };
    emit("head",art::head,p.head,1.3f);emit("leftEar",art::leftEar,p.head,1.2f);emit("rightEar",art::rightEar,p.head,1.2f);
    emit("body",art::body,p.torso,1.2f);emit("tail",art::tail,p.tail,1.2f);
    std::cout<<"]}\n";
}
