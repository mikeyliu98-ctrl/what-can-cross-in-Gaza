// Diffuse transport for the hospital. Off-line only, with Embree 4.
// The first 1280 columns hold a contact/irradiance map at 16 samples/m.
// The rest store 32 horizontal slices at 0.5 m pitch, 0.32 m vertically.
// R stores unoccluded ambient light. GBA store single diffuse sun bounces
// for the three exact sun directions selectable during the visit.
#include <embree4/rtcore.h>
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <vector>

struct Point {
    float x,y,z;
    Point operator*(float f) const {return {x*f,y*f,z*f};}
    Point operator+(Point b) const {return {x+b.x,y+b.y,z+b.z};}
    float dot(Point b) const {return x*b.x+y*b.y+z*b.z;}
};
struct Tri {unsigned a,b,c;};
struct Pixel {unsigned char v[4];};
static Pixel atlas[1408][1984];
static RTCScene scene;
constexpr float tau=6.28318530718f;
Point sun(float alt,float az) {
    alt*=tau/360; az*=tau/360;
    return {sinf(az)*cosf(alt),sinf(alt),cosf(az)*cosf(alt)};
}
const Point light[3]={sun(39,36),sun(65,-22),sun(19,-127)};
RTCRay ray(Point p,Point d) {
    return {p.x,p.y,p.z,.006f,d.x,d.y,d.z,0.f,85.f,~0u,0,0};
}
unsigned char pack(float v) {
    return (unsigned char)std::clamp(int(255*v+.5f),0,255);
}
Pixel trace(Point p,bool floor,int samples,unsigned seed) {
    float sum[4]={};
    float rotation=tau*float((seed*2654435761u)>>12)/1048576.f;
    float c=cosf(rotation),s=sinf(rotation);
    // Golden angle, cosine hemisphere for the floor, sphere for probes.
    for(int k=0;k<samples;k++) {
        float t=(k+.5f)/samples;
        float y=floor?sqrtf(t):t*2-1;
        float r=sqrtf(1-y*y);
        Point d{c*r,y,s*r};
        float next=-.737368879f*c-.675490294f*s;
        s=.675490294f*c-.737368879f*s; c=next;
        RTCRayHit hit{};
        hit.ray=ray(p,d);
        hit.hit.geomID=RTC_INVALID_GEOMETRY_ID;
        rtcIntersect1(scene,&hit);
        if(hit.hit.geomID==RTC_INVALID_GEOMETRY_ID) {
            sum[0]+=1;
            continue;
        }
        float dist=hit.ray.tfar;
        // Nearby objects block bounce light. Open sky contributes a
        // separate 34 percent. Intersections facing away are two-sided.
        sum[0]+=.66f*(1-expf(-dist*(floor?1.48f:1.04f)));
        Point n{hit.hit.Ng_x,hit.hit.Ng_y,hit.hit.Ng_z};
        n=n*((n.dot(d)>0?-1.f:1.f)/sqrtf(std::max(1e-20f,n.dot(n))));
        Point b=p+d*dist+n*.012f;
        for(int j=0;j<3;j++) {
            float diffuse=n.dot(light[j]);
            if(diffuse<=0) continue;
            auto shadow=ray(b,light[j]);
            rtcOccluded1(scene,&shadow);
            if(shadow.tfar>=0) sum[j+1]+=diffuse;
        }
    }
    Pixel out;
    out.v[0]=pack(sum[0]/samples);
    for(int j=1;j<=3;j++) out.v[j]=pack(sqrtf(sum[j]/samples));
    return out;
}
int main(int argc,char **argv) {
    if(argc!=4) return 1;
    int samples=atoi(argv[3]);
    std::ifstream input(argv[1],std::ios::binary|std::ios::ate);
    auto bytes=input.tellg();
    if(!input || bytes<=0 || bytes%36 || samples<=0) return 1;
    std::vector<Point> verts(bytes/12);
    input.seekg(0);
    if(!input.read(reinterpret_cast<char*>(verts.data()),bytes)) return 1;
    auto device=rtcNewDevice(nullptr);
    scene=rtcNewScene(device);
    auto mesh=rtcNewGeometry(device,RTC_GEOMETRY_TYPE_TRIANGLE);
    rtcSetSharedGeometryBuffer(mesh,RTC_BUFFER_TYPE_VERTEX,0,RTC_FORMAT_FLOAT3,verts.data(),0,sizeof(Point),verts.size());
    auto idx=static_cast<Tri*>(rtcSetNewGeometryBuffer(mesh,RTC_BUFFER_TYPE_INDEX,0,RTC_FORMAT_UINT3,sizeof(Tri),verts.size()/3));
    for(unsigned i=0;i<verts.size()/3;i++) idx[i]={i*3,i*3+1,i*3+2};
    rtcCommitGeometry(mesh);
    rtcAttachGeometry(scene,mesh);
    rtcReleaseGeometry(mesh);
    rtcCommitScene(scene);
    if(rtcGetDeviceError(device)!=RTC_ERROR_NONE) return 1;
    #pragma omp parallel for schedule(dynamic,4)
    for(int row=0;row<1408;row++) {
        for(int x=0;x<1984;x++) {
            bool ground=x<1280;
            int k=(row/176)*4+(x-1280)/176;
            Point p=ground? Point{(x+.5f)/16-40,.052f,(row+.5f)/16-46} :
                            Point{((x-1280)%176+.5f)*.5f-44,.16f+k*.32f,(row%176+.5f)*.5f-46};
            atlas[row][x]=trace(p,ground,samples,row*1984+x);
        }
    }
    rtcReleaseScene(scene);
    rtcReleaseDevice(device);
    std::ofstream out(argv[2],std::ios::binary);
    out.write(reinterpret_cast<const char*>(atlas),sizeof(atlas));
    return out?0:1;
}
