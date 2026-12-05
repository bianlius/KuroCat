// Export the neutral native eye paths in the same art space as the approved body reference.
#include "../../shared/MimikyuScene.hpp"
#include <iomanip>
#include <iostream>
using namespace kuromimikyu;
int main() {
    std::cout<<std::setprecision(9)<<"{\"paths\":[";bool first=true;
    auto emit=[&](const char* name,const Path& path,float stroke,bool envelope) {
        if(!first)std::cout<<',';first=false;
        std::cout<<"{\"name\":\""<<name<<"\",\"stroke\":"<<stroke<<",\"envelope\":"<<(envelope?"true":"false")<<",\"path\":[";
        bool start=true;
        for(const auto& c:path) {
            if(!start)std::cout<<',';start=false;std::cout<<"[\""<<c.op<<'"';
            const int points=c.op=='C'?3:c.op=='Q'?2:c.op=='Z'?0:1;
            for(int i=0;i<points*2;++i)std::cout<<','<<c.v[i];
            std::cout<<']';
        }
        std::cout<<"]}";
    };
    emit("paintedLeft",art::leftEye,1.7f,true);emit("paintedRight",art::rightEye,1.7f,true);
    Path left,right;bool next=false;
    for(const auto& c:art::bellyEyes){(next?right:left).push_back(c);if(c.op=='Z')next=true;}
    emit("realLeft",left,0,false);emit("realRight",right,0,false);
    std::cout<<"]}\n";
}
