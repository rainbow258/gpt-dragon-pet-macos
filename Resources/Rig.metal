#include <metal_stdlib>
using namespace metal;
// All pivots are measured in the original artist's 192 x 208 coordinate system.
struct Params {
    float4 clock;  // time, breath, hop, landing
    float4 face;   // cursor x/y, head tilt, blink
    float4 follow; // lag, hair, tail, wing
    float4 body;   // drag, petting, sleep, progress of reaction
    float4 mixin;  // pose, previous, dissolve, typing strength
};
struct Out {float4 position [[position]]; float2 uv;};
float influence(float2 v, float2 center, float2 radii) {
    float2 q = (v-center)/radii;
    return 1.-smoothstep(.05,1.,dot(q,q));
}
float2 turn(float2 q, float2 pivot, float a) {
    float s=sin(a), c=cos(a);
    float2 r=q-pivot;
    return pivot+float2(r.x*c-r.y*s,r.x*s+r.y*c);
}
vertex Out rig(uint id [[vertex_id]], constant Params &u [[buffer(0)]]) {
    float2 o=float2(id%97,id/97)*2., q=o;
    float t=u.clock.x, b=u.clock.y, hop=u.clock.z, land=u.clock.w;
    float2 aim=u.face.xy;
    int pose=int(u.mixin.x);
    bool working=pose==1;
    float drag=u.body.x, stroke=u.body.y, sleep=u.body.z;
    float side=o.x<96.?-1.:1.;
    float ax=abs(o.x-96.);
    float high=1.-smoothstep(100.,142.,o.y);
    float chest=1.-smoothstep(127.,181.,o.y);
    float neck=1.-smoothstep(93.,working?111.:120.,o.y);
    float bob=b*(working?1.18:1.68);
    float2 N=working?float2(89,105):float2(96,104);
    // Independent bones on the root. The skirt and feet stay grounded during breathing.
    float tail=influence(o,float2(46,167),float2(25,29));
    float hem=smoothstep(145.,184.,o.y)*smoothstep(13.,45.,ax);
    float2 lower=turn(o,float2(68,153),u.follow.z*.22);
    q+=tail*(lower-o);
    q.x+=hem*(1.35*u.follow.y+drag*3.);
    q.y-=bob*chest;
    float lean=aim.x*(working?1.6:3.1)+u.follow.x*1.25;
    q.x+=lean*chest;
    q.y+=chest*land*3.2;
    // Wing shoulders, wing tips and distal locks are weighted separately.
    float wing=smoothstep(30.,58.,ax)*smoothstep(95.,119.,o.y)*(1.-smoothstep(129.,156.,o.y));
    float2 wing0=float2(96.+side*29.,119.);
    float2 flap=turn(o,wing0,u.follow.w*.175*side);
    q+=wing*(flap-o);
    float hair=smoothstep(28.,52.,ax)*smoothstep(65.,94.,o.y)*(1.-smoothstep(103.,127.,o.y));
    q.x+=hair*(u.follow.y*2.4+u.follow.x*3.0);
    q.y+=hair*side*u.follow.y;
    // Neck pitch and yaw include depth, with the face in front of the hair and ears.
    float2 r=o-N;
    float z=sqrt(max(.0,1.-dot(r/float2(48,60)+float2(0,.5),r/float2(48,60)+float2(0,.5))));
    float yRot=aim.x*(working?.054:.086), xRot=aim.y*(working?.044:.077);
    float2 parallax=float2(z*39.*sin(yRot)+r.x*(cos(yRot)-1.),
                           z*33.*sin(xRot)+r.y*(cos(xRot)-1.));
    q+=neck*(turn(o,N,u.face.z)-o+parallax);
    q.y+=high*(stroke*1.7+sleep*1.25);
    float lock=influence(o,float2(95,21),float2(22,21));
    q.x+=lock*(u.follow.y*2.+u.follow.x*3.6);
    if(working){
        // Alternating wrists. Keep the palm, keyboard and screen separate.
        float left=influence(o,float2(81,126),float2(7.6,5.2));
        float right=influence(o,float2(95,127),float2(9.,5.9));
        float phase=33.*t+1.3*sin(4.7*t);
        q.y-=u.mixin.w*(left*max(0.,sin(phase))*1.65+right*max(0.,-sin(phase)) * 1.85);
        q.x+=u.mixin.w*right*.64*sin(t*5.8);
        float screen=influence(o,float2(65,124),float2(26,19));
        q.y+=screen*.24*sin(phase*2.);
    }
    if(pose==3 || pose==4) {
        float wave=influence(o,float2(70,111),float2(13,16));
        q+=wave*(turn(o,float2(74,124),.27*sin(t*15.))-o);
    }
    if(pose==5) {q.y+=influence(o,float2(96,119),float2(17,16))*sin(t*13.5)*2.;}
    // Secondary motion when picked up. All bones inherit the root transform.
    q=turn(q,float2(96.,69.),drag*.125);
    q.y-=hop;
    q.x+=drag*3.;
    return {float4((q.x-96.)/96.,(104.-q.y)/104.,0,1),o/float2(192.,208.)};
}
constexpr sampler smp(filter::linear,address::clamp_to_zero);
float4 fetchPose(texture2d_array<float> art, int pose, float2 uv, constant Params &u) {
    float2 wh=float2(192,208),p=uv*wh;
    bool work=pose==1;
    bool left=p.x<(work?87.:96.);
    float2 eye=work?(left?float2(73.5,92.2):float2(102.,90.6)):(left?float2(80.5,88.9):float2(111.,87.9));
    float2 a=p-eye;
    if (pose==2) {
        float mouth=(1.-smoothstep(25.,31.,abs(p.x-96.)))*(1.-smoothstep(11.,14.,abs(p.y-91.)));
        return mix(art.sample(smp,uv,0),art.sample(smp,uv,2),mouth);
    }
    if ((pose==0||work) && abs(a.x)<12.5 && abs(a.y)<9.) {
        float k=influence(a,float2(.0,1.3),float2(8.6,5.8));
        float2 shift=(work?float2(.35,.25):float2(1.25,.91))*u.face.xy*k;
        float4 col=art.sample(smp,(p-shift)/wh,pose);
        // Close the upper lid over the stationary iris, preserving the lash silhouette.
        float xx=a.x/(work?8.1:8.9),blink=u.face.w;
        float edge=1.-smoothstep(.82,1.14,abs(xx));
        float bottom=(work?5.1:6.55)-xx*xx*1.3;
        float top=(work?-4.3:-5.9)+xx*xx*1.55;
        float closed=1.15+1.45*(1.-xx*xx);
        float eyelid=mix(top,closed,blink);
        float mask=edge*smoothstep(-2.,-.1,a.y-top)*(1.-smoothstep(bottom-.4,bottom+.6,a.y));
        float cover=1.-smoothstep(eyelid-.1,eyelid+1.,a.y);
        float opacity=mask*max(cover,smoothstep(.73,.98,blink))*smoothstep(0.,.40,blink);
        float4 flesh=mix(float4(1.,.93,.91,1.),float4(.98,.89,.87,1.),smoothstep(.0,1.,abs(xx)));
        float lash=1.-smoothstep(.33,1.38,abs(a.y-eyelid)+.36*abs(xx));
        col=mix(col,flesh,opacity);
        col=mix(col,float4(.20,.16,.245,1.),lash*edge*smoothstep(0.,.32,blink));
        return col;
    }
    float4 base=art.sample(smp,uv,pose);
    if (base.a<.98) return base;
    float4 adj=art.sample(smp,uv,pose,int2(1,0))+art.sample(smp,uv,pose,int2(-1,0))+art.sample(smp,uv,pose,int2(0,-1))+art.sample(smp,uv,pose,int2(0,1));
    if(adj.a>3.98) base.rgb=clamp(base.rgb+.26*(base.rgb-.25*adj.rgb),0.,1.);
    return base;
}
fragment float4 drawPet(Out in [[stage_in]], constant Params &u [[buffer(0)]], texture2d_array<float> art [[texture(0)]]) {
    int pose=int(u.mixin.x);
    float4 pixel=fetchPose(art,pose,in.uv,u);
    if(u.mixin.z<.999) pixel=mix(fetchPose(art,int(u.mixin.y),in.uv,u),pixel,u.mixin.z);
    return pixel;
}
vertex Out plane(uint id [[vertex_id]]) {
    float2 p=float2(id==1?2.:0.,id==2?2.:0.);
    return {float4(p*2.-1.,0.,1.),float2(p.x,1.-p.y)*float2(192,208)};
}
float4 over(float4 bg,float4 fg) {return fg+bg*(1.-fg.a);}
float4 paint(float3 c,float a){return float4(c*a,a);}
float star(float2 q){
    float2 v=abs(q);
    return 1.-smoothstep(.84,1.04,v.x+v.y+3.8*v.x*v.y);
}
fragment float4 extras(Out in [[stage_in]],constant Params &u [[buffer(0)]]){
    float2 p=in.uv;
    float4 out=0.;
    float phase=u.body.w;
    int pose=int(u.mixin.x);
    if(pose==2 || pose==5 || pose==6 || pose==4) {
        for(int i=0;i<5;i++){
            float v=clamp((phase-.086*i)*1.62,0.,1.);
            float h=sin(v*3.14159);
            if (h<.01)continue;
            float s=(i%2==0?1.:-1.);
            float2 center=float2(96.+s*(48.+i*4.+v*9.),57.+i*12.-v*37.);
            float2 q=(p-center)/((i==0?9.:5.)*h);
            float3 warm=float3(1.,.81,.40);
            if(i==0&&pose!=5){
                q.x+=.19*q.y;
                q.y+=.66*sqrt(abs(q.x))-.18;
                float l=length(q);
                out=over(out,paint(mix(float3(1.,.44,.61),float3(1.),smoothstep(.70,.93,l)),(1.-smoothstep(.90,1.07,l))*h));
            }else{
                out=over(out,paint(float3(1.),star(q*.71)*h));
                out=over(out,paint(warm,star(q)*h));
            }
        }
    }
    if (pose==7 && p.x>127. && p.y<87.){
        for(int j=0;j<3;j++){
            float v=fract(u.clock.x*.38+float(j)/3.);
            float2 q=(p-float2(137.+v*28.+4.*sin(v*6.),79.-v*56.))/(3.0+v*4.);
            q.y+=.18*q.x;
            float d=min(abs(abs(q.y)-.84),abs(q.x+q.y)*.707);
            d=max(d,max(abs(q.x)-.97,abs(q.y)-1.));
            float alpha=sin(v*3.14159);
            out=over(out,paint(float3(1.),alpha*(1.-smoothstep(.27,.45,d))));
            out=over(out,paint(float3(.46,.35,.72),alpha*(1.-smoothstep(.10,.23,d))));
        }
    }
    return out;
}
