#include <metal_stdlib>
using namespace metal;
// All pivots are measured in the original artist's 192 x 208 coordinate system.
struct Params {
    float4 clock;  // time, breath, hop, landing
    float4 face;   // cursor x/y, head tilt, blink
    float4 follow; // lag, hair, tail, wing
    float4 body;   // drag, petting, sleep, progress of reaction
    float4 mixin;  // pose, previous, dissolve, idle smile
    float4 greeting; // wave angles (radians), clap separation and lift (pixels)
    float4 typing; // far and near lift, far and near horizontal reach
    float4 idle;   // upper body lift, arm extension, happy eyelids
    float4 features; // wink side, blush, reserved, open mouth
    float4 touch;    // horn, wing, tail, fringe
    float4 effects;  // butterfly, breath, surprise
    float4 reach, elbow; // wrist, blend, angle and elbow position
    float4 desk;     // hinge closure, seated dip, look up, gather hands
    float4 physics;  // leg swing, impact, pickup, peek angle
    float4 natural; // edge displacement, catchlight, forelock lag, tail curl
    float4 habit, prop; // activity, hands, reach, time and prop articulation
    float4 secondary;   // ear, forelock, distal tail, far wing
    float4 fabric;      // eye lead xy, skirt, cuffs
};
struct Out {float4 position [[position]]; float2 uv; float2 local;};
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
    float distal=influence(o,float2(42.,156.),float2(22.,23.));
    float2 lower=turn(o,float2(68,153),mix(u.follow.z,u.secondary.z,distal)*.22);
    q+=tail*(lower-o);
    // The tip coils around a point on the outside of the skirt.
    float curl=u.natural.w*distal*(1.-u.habit.y);
    q+=curl*(turn(o,float2(46.,167.),.32)-o+float2(1.1,-1.3));
    float pull=u.touch.z;
    float tip=influence(o,float2(46,157),float2(20,23));
    q+=tip*float2(7.*max(pull,0.)-3.*min(pull,0.),7.*pull);
    q.x+=hem*(1.35*u.follow.y+drag*2.+u.fabric.z*1.9);
    q.y+=hem*side*(.76*u.fabric.z+.24*b);
    q.y-=bob*chest;
    float lean=aim.x*(working?1.6:3.1)+u.follow.x*1.25;
    q.x+=lean*chest;
    q.y+=chest*land*3.2;
    // Wing shoulders, wing tips and distal locks are weighted separately.
    float wing=smoothstep(30.,58.,ax)*smoothstep(95.,119.,o.y)*(1.-smoothstep(129.,156.,o.y));
    float2 wing0=float2(96.+side*29.,119.);
    float localFlap=u.touch.y*(side==u.effects.w?.83:.12);
    float wingBeat=side<0.?u.secondary.w:u.follow.w;
    float2 flap=turn(o,wing0,(wingBeat+localFlap)*.175*side);
    q+=wing*(flap-o);
    float hair=smoothstep(28.,52.,ax)*smoothstep(65.,94.,o.y)*(1.-smoothstep(103.,127.,o.y));
    q.x+=hair*(u.follow.y*2.4+u.follow.x*3.0);
    float tips=smoothstep(40.,58.,ax)*smoothstep(105.,139.,o.y)*(1.-smoothstep(142.,156.,o.y));
    q.x+=tips*u.natural.z*1.55;
    float fringe=influence(o,float2(N.x,67.),float2(27.,21.));
    q.x+=fringe*u.natural.z*.84*(1.-smoothstep(73.,82.,o.y));
    q.y+=hair*side*u.follow.y;
    // Neck pitch and yaw include depth, with the face in front of the hair and ears.
    float2 r=o-N;
    float z=sqrt(max(.0,1.-dot(r/float2(48,60)+float2(0,.5),r/float2(48,60)+float2(0,.5))));
    float yRot=aim.x*(working?.054:.086), xRot=aim.y*(working?.044:.077);
    float2 parallax=float2(z*39.*sin(yRot)+r.x*(cos(yRot)-1.),
                           z*33.*sin(xRot)+r.y*(cos(xRot)-1.));
    q+=neck*(turn(o,N,u.face.z)-o+parallax);
    float2 earRoot=working?float2(122.,87.):float2(128.,87.);
    float earTip=influence(o,earRoot+float2(10.,-2.),float2(11.,7.));
    q+=earTip*(turn(o,earRoot,-.27*u.secondary.x)-o);
    // Slight lag at the ends of the cheek locks, clear of both eyes.
    float locks=influence(o,float2(N.x+side*24.,109.),float2(8.,12.));
    q.x+=locks*(u.follow.x*1.07+.36*side*b);
    float bangs=influence(o,float2(86,76),float2(16,14));
    q+=bangs*float2(-3.3,-1.22)*u.touch.w;
    // Legs swing with a lag behind the hand. The dress settles after impact.
    float legSide=clamp((o.x-96.)/6.,-1.,1.);
    float ankle=smoothstep(155.,192.,o.y)*(1.-smoothstep(11.,24.,ax));
    q.x+=ankle*(u.physics.x*3.2+legSide*u.physics.z*1.55);
    q.y-=ankle*(u.physics.z*2.15+legSide*u.physics.x*2.4);
    q.y+=u.physics.y*(chest*5.2-hem*1.9);
    q.y+=u.physics.y*(2.1*hair-2.3*influence(o,float2(95,21),float2(22,21)));
    q.x+=u.physics.y*hem*side*3.1;
    q.y+=(1.-smoothstep(112.,185.,o.y))*u.desk.y*2.7;
    q.x+=side*hem*u.desk.y*2.3;
    q.y+=high*(stroke*1.7+sleep*1.25);
    float lock=influence(o,float2(95,21),float2(22,21));
    q.x+=lock*(u.follow.y*2.+u.follow.x*3.6);
    q+=lock*(turn(o,float2(92.,38.),.154*u.secondary.y)-o);
    q.y-=lock*1.8*u.secondary.y;
    if(pose==0 || pose==7 || working) {
        q.y-=u.idle.x*chest;
        float arm=influence(o,float2(96.+side*28.,141.),float2(16,24));
        float shoulder=influence(o,float2(96.+side*15.,114.),float2(13.,11.));
        q+=shoulder*float2(.32*side,-.55)*b;
        q+=arm*float2(side*.65,.96)*u.fabric.w*(1.-u.habit.y);
        q+=arm*(turn(o,float2(96.+side*15.,119.),-side*u.idle.y*.24)-o);
    }
    if(working){
        float cuff=influence(o,float2(111,128),float2(12,14))*smoothstep(104.,110.,o.x);
        q.y-=cuff*u.typing.y*1.35;
        q.x+=cuff*u.typing.w*.85;
    }
    if(pose==5) {
        // Only the sleeves follow the wrists. Keep the collar centered.
        float cuff=influence(o,float2(o.x<98.?89.:107.,119.),float2(15,17));
        cuff*=smoothstep(103.,113.,o.y);
        q.x+=clamp((o.x-98.)/5.,-1.,1.)*cuff*u.greeting.z;
        q.y-=cuff*u.greeting.w;
    }
    // Copy the chest's translation, but no head, hair or wing deformation.
    float2 local = q - float2(lean,land*3.2-bob+0.50*stroke*1.7);
    // Secondary motion when picked up. All bones inherit the root transform.
    q=turn(q,float2(96.,69.),drag*.125);
    q.y-=hop;
    q=turn(q,float2(96.,87.),u.physics.w);
    q.x+=drag*3.+u.natural.x;
    return {float4((q.x-96.)/96.,(104.-q.y)/104.,0,1),o/float2(192.,208.),local};
}
constexpr sampler smp(filter::linear,address::clamp_to_zero);
float4 fetchPose(texture2d_array<float> art, int pose, float2 uv, float2 local, constant Params &u) {
    float2 wh=float2(192,208),p=uv*wh;
    if(pose==1 && p.x>72. && p.x<118. && p.y>111. && p.y<139.) {
        float4 base=art.sample(smp,uv,pose);
        // Sample in laptop coordinates. The deck stays still
        // while both hands rotate around the cuffs and reach across rows.
        float2 far=turn(p-float2(u.typing.z*.78-.35,-2.3*u.typing.x),
                        float2(77.,124.),u.typing.x*.34);
        float2 near=turn(p-float2(u.typing.w*1.32,-1.54*u.typing.y),
                         float2(107.,130.),-u.typing.y*.25);
        uint layer=art.get_array_size()-3;
        float4 front=0.,back=0.;
        for(int i=0;i<4;i++){
            float2 offset=float2(i%2,i/2)*.46-.23;
            back+=art.sample(smp,(far-float2(68,112)+offset)*4./wh,layer)*.25;
            front+=art.sample(smp,(near-float2(68,88)+offset)*4./wh,layer)*.25;
        }
        // The lid occludes the far wrist. Fade only at the sleeve seams.
        back*=smoothstep(0.,1.25,p.x-76.-.418*(p.y-121.5))*(1.-smoothstep(132.,135.,far.y));
        front*=smoothstep(118.,122.,near.y)*(1.-smoothstep(109.,113.,near.x));
        base=back+base*(1.-back.a);
        return front+base*(1.-front.a);
    }
    if(pose==5 && p.x>71. && p.x<125. && p.y>90. && p.y<137.) {
        float4 base=art.sample(smp,uv,pose);
        // Mirror one palm about the clasp. Rotate about the wrist, outside
        // the deforming mesh, so the fingers can't stretch or cross.
        float2 handPos=float2(abs(local.x-98.)-u.greeting.z,local.y-106.8+u.greeting.w);
        float2 src=turn(handPos,float2(5.6,11.8),-u.greeting.z*.041);
        // Filter the small linework at sprite scale to match the painted sleeves.
        float4 hand=0.;
        for(int y=-1;y<=1;y++) for(int x=-1;x<=1;x++) {
            float2 coord=(src+float2(4,3)+float2(x,y)*.36)*8./wh;
            hand+=art.sample(smp,coord,art.get_array_size()-2)/9.;
        }
        hand*=1.-smoothstep(14.4,16.6,src.y);
        return hand+base*(1.-hand.a);
    }
    if ((pose==3 || pose==4) && p.x>38. && p.x<98. && p.y>73. && p.y<138.) {
        // Reveal hair behind the hand from the original resting pose. Keep the cuff.
        float4 base=art.sample(smp,uv,pose);
        float top=smoothstep(92.0,94.0,p.y);
        float bottom=1.-smoothstep(113.,118.,p.y);
        float sides=smoothstep(60.,63.,p.x)*(1.-smoothstep(79.,82.,p.x));
        base=mix(base,art.sample(smp,uv,0),top*bottom*sides);
        // Undo the two joint transforms in order. Fingertips and palm always
        // share a rigid transform. Only the wrist seam flexes over four pixels.
        float2 arm=turn(local,float2(72.,118.),-u.greeting.x);
        float2 src=turn(arm,float2(74.1,109.),-u.greeting.y*(1.-smoothstep(108.,112.,arm.y)));
        float4 hand=art.sample(smp,src/wh,art.get_array_size()-1)*(1.-smoothstep(114.,119.,src.y));
        return hand+base*(1.-hand.a);
    }
    bool work=pose==1;
    bool left=p.x<(work?87.:96.);
    float2 eye=work?(left?float2(73.5,92.2):float2(102.,90.6)):(left?float2(80.5,88.9):float2(111.,87.9));
    float2 a=p-eye;
    if (pose==2) {
        float face=(1.-smoothstep(25.,31.,abs(p.x-96.)))*(1.-smoothstep(11.,14.,abs(p.y-91.)));
        return mix(art.sample(smp,uv,0),art.sample(smp,uv,2),face);
    }
    if (pose==0 && u.mixin.w>0. && abs(p.x-96.)<8. && p.y>94. && p.y<103.) {
        float mouth=influence(p,float2(96,98),float2(8,5));
        return mix(art.sample(smp,uv,0),art.sample(smp,uv,2),mouth*u.mixin.w);
    }
    if ((pose==0||work) && abs(a.x)<13. && abs(a.y)<10.) {
        float blink=max(u.face.w,max(0.,(left?-1.:1.)*u.features.x));
        float k=influence(a,float2(.0,1.3),float2(8.6,5.8));
        float2 gaze=clamp(u.face.xy+.92*u.fabric.xy,float2(-1.1),float2(1.1));
        float reading=u.habit.x==2.?u.habit.z:0.;
        float2 shift=(work?float2(.35,.25):float2(1.35,1.04)+reading*float2(.64,.57))*gaze*k;
        float4 col=art.sample(smp,(p-shift)/wh,pose);
        // Light follows the existing iris. Fade before the lash crosses it.
        float2 shine=a-shift+float2(1.62,work?.25:1.06);
        float lit=influence(shine,float2(0.),float2(1.56,1.39))*u.natural.y;
        lit*=1.-smoothstep(.02,.32,blink);
        col.rgb=mix(col.rgb,float3(.99,.98,1.),lit);
        if(blink<=0.) return col;
        // The stretch and nod share the artist's happy lashes and cheek tint.
        // Close from both edges of the iris instead of dissolving the two eyes.
        float joy=work?u.desk.z:u.idle.z;
        float side=left?-1.:1.;
        float x=a.x/(work?7.9:8.85);
        float outer=x*side;
        float arch=x*x;
        float openY=(work?-3.6:-5.7)+1.55*arch-.46*outer;
        float restY=1.22-1.6*arch-.21*outer;
        float happyY=(left?.34:-.65)+1.36*arch+.42*outer;
        // Preserve the curve of the upper lash through the half-blink.
        // Linear interpolation alone flattens the two opposing arcs.
        float arc=.91*sin(3.141593*blink)*(1.-joy)*(1.-min(1.,arch));
        float lid=mix(openY,mix(restY,happyY,joy),blink)-arc;
        float lower=mix((work?5.2:6.4)-1.7*arch,lid,smoothstep(.34,1.,blink));
        float edge=1.-smoothstep(.91,1.15,abs(x));
        float mask=edge*smoothstep(-8.9,-6.65,a.y)*(1.-smoothstep(5.95,7.65,a.y));
        if(work) {
            // The bangs and the face outline cross the corners of the eyes.
            // Follow the narrowing cheek contour below each outer lash.
            float outX=left?73.5-p.x:p.x-102.;
            float corner=(left?7.9:8.0)-.46*max(0.,a.y+2.);
            float sides=(1.-smoothstep(corner-1.,corner+.92,outX))*smoothstep(-9.2,-7.3,outX);
            float start=(left?-5.4:-5.3)+1.65*arch-.9*outer;
            float end=5.34-1.4*arch;
            mask=sides*smoothstep(start-1.33,start+.66,a.y)*(1.-smoothstep(end-.66,end+1.23,a.y));
        }
        float cover=max(1.-smoothstep(lid-.4,lid+.63,a.y),smoothstep(lower-.7,lower+.45,a.y));
        float4 peach=float4(1.,.965,.947,1.);
        peach.rgb+=float3(0.,-.079,-.067)*smoothstep(1.,6.,a.y);
        float4 skin=work?peach:art.sample(smp,uv,2);
        float lashArea=(1.-smoothstep(1.8,3.4,abs(a.y-happyY)))*(1.-smoothstep(.79,1.01,abs(x)));
        skin=mix(skin,peach,lashArea);
        col=mix(col,skin,mask*cover*smoothstep(0.,.20,blink));
        // Carry the painted lash from the sleeping pose along the eyelid.
        // Read just its ink so the original bangs and cheeks stay in place.
        float span=mix(1.06,.81,blink);
        float sx=x/span;
        float2 anchor=left?float2(76.4,87.9):float2(103.2,84.85);
        float offset=left?(.78*sx*sx+.35*sx):(.5*sx*sx+1.03*sx);
        float dy=a.y-lid;
        float2 inkUV=anchor+float2(sx*(left?6.1:7.15),dy*1.05-offset);
        float4 ink=art.sample(smp,inkUV/wh,7);
        float density=(1.-smoothstep(.24,.93,ink.r))*(1.-smoothstep(.8,1.12,abs(sx)));
        density*=1.-smoothstep(1.04,1.92,abs(dy)+.61*smoothstep(.56,1.,abs(sx)));
        density*=1.-.25*smoothstep(.67,1.,abs(sx));
        col=mix(col,ink,density*smoothstep(0.,.22,blink));
        if(joy>0.){
            float rim=(1.-smoothstep(10.5,12.8,abs(a.x)))*(1.-smoothstep(7.6,9.8,abs(a.y)));
            float2 happyUV=work ? (a+(left?float2(80.5,88.9):float2(111.,87.9)))/wh : uv;
            if(work) rim*=mask;
            col=mix(col,art.sample(smp,happyUV,2),rim*joy*smoothstep(.72,.99,blink));
        }
        return col;
    }
    float4 base=art.sample(smp,uv,pose);
    if (base.a<.98) return base;
    float4 adj=art.sample(smp,uv,pose,int2(1,0))+art.sample(smp,uv,pose,int2(-1,0))+art.sample(smp,uv,pose,int2(0,-1))+art.sample(smp,uv,pose,int2(0,1));
    if(adj.a>3.98) base.rgb=clamp(base.rgb+.26*(base.rgb-.25*adj.rgb),0.,1.);
    return base;
}
float4 over(float4 bg,float4 fg) {return fg+bg*(1.-fg.a);}
float4 paint(float3 c,float a){return float4(c*a,a);}
float ellipse(float2 v,float2 r) {
    return 1.-smoothstep(-.48,.48,(length(v/r)-1.)*min(r.x,r.y));
}
float lineWeight(float2 p,float2 a,float2 b,float radius) {
    float2 ab=b-a;
    float2 v=p-a-ab*clamp(dot(p-a,ab)/max(.01,dot(ab,ab)),0.,1.);
    return 1.-smoothstep(radius-.48,radius+.48,length(v));
}
float4 piece(texture2d_array<float> art,float2 p,float2 lower,float2 upper) {
    if(any(p<lower)||any(p>upper)) return 0.;
    float4 pixel=0.;
    for(int i=0;i<4;i++) {
        float2 delta=float2(i%2,i/2)*.39-.195;
        pixel+=.25*art.sample(smp,(p+delta)/float2(48,52),10);
    }
    return pixel;
}
float2 along(float2 p,float2 a,float2 b) {
    float2 d=b-a;
    float len=max(1.,length(d));
    return float2(dot(p-a,float2(d.y,-d.x)/len),dot(p-a,d)/(len*len));
}
float4 sleeve(float4 base,float2 p,float2 uv,texture2d_array<float> art,constant Params &u) {
    float2 wr=u.reach.xy,el=u.elbow.xy;
    float2 shoulder=float2(81.,117.);
    float2 mid=along(p,shoulder,el);
    float2 low=along(p,el,wr);
    float4 arm=piece(art,float2(8.+mid.x,5.+mid.y*15.),float2(0),float2(16,25));
    float4 cuff=piece(art,float2(27.+low.x,7.+low.y*15.),float2(16,0),float2(38,27));
    float2 hp=turn(p,wr,-u.reach.w)-wr;
    float4 fingers=piece(art,float2(24.-hp.x,35.-hp.y),float2(17,30),float2(31,47));
    float4 clear=base;
    if(uv.x>58./192. && uv.x<87./192. && uv.y>115./208. && uv.y<152./208.)
        clear=art.sample(smp,uv,8);
    return mix(base,over(over(over(clear,arm),cuff),fingers),u.reach.z);
}
float4 laptop(float4 base,float2 p,texture2d_array<float> art,float closure) {
    // Rotate the screen around its projected hinge. Keep the keyboard and
    // the hand resting on the right edge in front of the folded lid.
    float2 a=float2(52.1,133.4),b=float2(82.2,138.1);
    float angle=closure*1.94;
    float2 v=float2(-8.9,-22.9)*cos(angle)+float2(21.,-6.36)*sin(angle);
    v.y-=closure*8.4;
    float2 c=a+v,d=b+v;
    float2 ab=b-a,r=p-a;
    float det=ab.x*v.y-ab.y*v.x;
    float2 st=float2(r.x*v.y-r.y*v.x,ab.x*r.y-ab.y*r.x)/det;
    float2 dist=min(st,1.-st)*float2(28.,abs(det)/30.);
    float edge=min(dist.x,dist.y);
    float outline=max(max(lineWeight(p,a,b,.85),lineWeight(p,b,d,.74)),
                      max(lineWeight(p,c,d,.75),lineWeight(p,c,a,.74)));
    float4 plate=art.sample(smp,p/float2(192,208),9);
    float3 silver=mix(float3(.644,.629,.676),float3(.776,.75,.81),clamp(st.y,.0,1.)*.54+closure*.3);
    silver+=.13*lineWeight(p,c-v*.075,d-v*.075,.53);
    float4 lid=over(paint(silver,smoothstep(-.56,.46,edge)),paint(float3(.37,.34,.42),outline*.93));
    float4 other=art.sample(smp,(p-float2(68,112))*4./float2(192,208),art.get_array_size()-3);
    other*=smoothstep(75.,79.,p.x)*(1.-smoothstep(132.,135.,p.y))*smoothstep(117.,121.,p.y);
    float4 composed=over(over(plate,other),lid);
    // Bring the near hand across the edge as the lid folds over the keys.
    if(p.x>74. && p.x<116. && p.y>104. && p.y<140.) {
        // Keep the finger spacing fixed as the palm pivots around the cuff.
        float engage=smoothstep(.04,.41,closure);
        float2 wrist=float2(106.,129.);
        float2 aim=mix(float2(89.,131.),d+float2(-3.,1.3),engage);
        float rotation=clamp(atan2(wrist.y-aim.y, max(12.,wrist.x-aim.x))+.117,0.,.95);
        float2 slide=float2(-3.4,-1.1)*sin(closure*3.141593);
        float2 src=turn(p-slide,wrist,-rotation);
        float4 hand=art.sample(smp,(src-float2(68,88))*4./float2(192,208),art.get_array_size()-3);
        hand*=smoothstep(119.,123.,src.y)*(1.-smoothstep(108.,112.,src.x))*(1.-smoothstep(133.9,136.,src.y));
        composed=over(composed,hand);
    }
    return mix(base,composed,smoothstep(0.,.09,closure));
}
float4 detail(float4 base,int pose,float2 uv,float2 local,texture2d_array<float> art,constant Params &u) {
    float2 p=uv*float2(192,208);
    if(pose==1 && u.desk.x>0. && p.x>39. && p.x<116. && p.y>102. && p.y<143.)
        base=laptop(base,p,art,u.desk.x);
    if(pose!=0 && pose!=1) return base;
    float2 center=pose==1?float2(89,100.7):float2(95.6,98.1);
    float2 mouth=p-center;
    float blush=u.features.y;
    if(blush>0. && p.y>84. && p.y<105.) {
        float side=p.x<96.?-1.:1.;
        float2 cheek=p-float2(96.+side*17.,94.-side*.75);
        float pink=influence(cheek,float2(0),float2(9.,4.5));
        float stripes=.5+.5*cos(2.2*cheek.x+cheek.y);
        base.rgb=mix(base.rgb,float3(1.,.51,.52),pink*blush*(.24+.17*stripes));
    }
    float open=u.features.w;
    float grin=pose==1?u.desk.z:0.;
    if(max(open,grin)>0. && abs(mouth.x)<7. && abs(mouth.y)<4.3) {
        float erase=influence(mouth,float2(0),float2(6.5,3.6))*min(1.,3.*max(open,grin));
        base.rgb=mix(base.rgb,float3(1.,.959,.938),erase);
        float width=2.63*open+3.41*grin;
        float height=2.94*open+1.38*grin;
        float2 size=max(float2(.12),float2(width,height));
        float outer=ellipse(mouth,size);
        float inside=ellipse(mouth,size*.78);
        float3 inner=mix(float3(.63,.235,.34),float3(1.,.686,.686),smoothstep(-1.,.33,mouth.y));
        base=over(base,paint(mix(float3(.78,.41,.44),inner,inside),outer*min(1.,2.*(open+grin))));
    }
    if(u.reach.z>0. && p.x>31. && p.x<103. && p.y>54. && p.y<171.)
        base=sleeve(base,local+float2(0,u.idle.x),uv,art,u);
    return base;
}
float4 layer(texture2d_array<float> art,int pose,float2 uv,float2 local,constant Params &u) {
    return detail(fetchPose(art,pose,uv,local,u),pose,uv,local,art,u);
}
float4 pastime(float4 base,Out in,constant Params &u,texture2d_array<float> art,texture2d<float> props) {
    float2 p=in.uv*float2(192.,208.);
    if(p.y<83. || p.x<23. || p.x>169.) return base;
    float4 clear=base;
    if(p.y>115. && p.y<152. && abs(p.x-96.)<39.) clear=art.sample(smp,in.uv,11);
    float2 local=in.local+float2(0.,u.idle.x);
    if(u.habit.x>=3.) {
        bool sit=u.habit.x==4.;
        float settle=sit ? step(.5,u.prop.w):0.;
        float lap=smoothstep(107.,132.,p.y);
        float rise=sit ? -3.8*settle : 3.3*u.prop.x;
        float2 folded=p+float2(2.,rise*lap*(1.-smoothstep(135.,151.,p.y)));
        float4 body=art.sample(smp,folded/float2(192.,208.),12);
        float inside=1.-smoothstep(28.,39.,abs(p.x-96.));
        clear=mix(base,body,inside*smoothstep(105.,113.,p.y)*(1.-smoothstep(142.,150.,p.y)));
        if(sit) {
            float trim=max(smoothstep(144.,146.,p.y)*inside,smoothstep(149.,151.,p.y));
            clear*=1.-trim*settle;
        }
        local=p;
    }
    // Paint at 3x, then use a small reconstruction filter to match the
    // line softness of the original sprite. Sample in physical chest space.
    float4 layer=0.;
    for(int i=0;i<4;i++){
        float2 offset=(float2(i%2,i/2)-.5)*.49;
        layer+=props.sample(smp,(local+offset-float2(24,84))/float2(144,124))*.25;
    }
    if(u.habit.x==4.) {
        float ax=abs(p.x-96.);
        float top=139.6+4.6*smoothstep(9.,17.,ax)+3.*smoothstep(24.,38.,ax);
        top+=.86*sin(ax*.93)+.68*sin(ax*.58);
        layer*=smoothstep(top-1.65,top+1.65,p.y);
    }
    // The base already contains two hands. Switch the complete silhouette
    // on the low beat, so even a slow capture cannot expose a second pair.
    return over(clear,layer);
}
fragment float4 drawPet(Out in [[stage_in]], constant Params &u [[buffer(0)]], texture2d_array<float> art [[texture(0)]],texture2d<float> props [[texture(1)]]) {
    int pose=int(u.mixin.x),old=int(u.mixin.y);
    float fade=u.mixin.z;
    if(fade>=.999) {
        float4 base=layer(art,pose,in.uv,in.local,u);
        if(pose==0 && u.habit.y>=.5) return pastime(base,in,u,art,props);
        return base;
    }
    float2 p=in.uv*float2(192,208);
    if((pose==1 && old==0)||(pose==0 && old==1)){
        // Register the tuft, horns and eyes separately. The face moves
        // down as she turns, while the ornament moves almost horizontally.
        float seated=pose==1 ? fade:1.-fade;
        float right=smoothstep(58.,131.,p.x);
        float eyes=smoothstep(39.,88.,p.y);
        float2 skull=mix(float2(-3.6,3.5),float2(-9.7,.2),right);
        float2 head=mix(skull,float2(-6.85,4.0),eyes);
        float neck=smoothstep(94.,119.,p.y);
        float2 shift=mix(head,float2(-4.,1.),neck);
        // Feet come together below the knees. The hem fans out instead.
        float side=clamp((p.x-94.)/14.,-1.,1.);
        float edge=smoothstep(17.,41.,abs(p.x-94.));
        float2 feet=mix(float2(-8.-2.4*side,-2.),float2(5.*side,-3.),edge);
        shift=mix(shift,feet,smoothstep(142.,189.,p.y));
        float2 standing=p-shift*seated;
        float2 sitting=p+shift*(1.-seated);
        float gather=u.desk.w;
        float hands=influence(standing,float2(96.+side*24.,138.),float2(23.,18.));
        standing+=gather*hands*float2(6.5*side,5.);
        float lap=influence(sitting,float2(83.,133.),float2(60.,25.));
        sitting-=float2(2.,5.)*lap*gather;
        float2 wh=float2(192,208);
        float4 standingArt=layer(art,0,standing/wh,in.local,u);
        float4 seatedArt=layer(art,1,sitting/wh,in.local,u);
        // Change the painted silhouette at the bottom of the dip. Keep
        // the whole hand and the folded computer on the same exposure.
        float lower=smoothstep(104.,119.,p.y);
        float knees=smoothstep(146.,173.,p.y);
        float beat=.43+.13*lower-.19*knees;
        float span=mix(.059,.046,lower);
        float blend=mix(smoothstep(beat-span,beat+span,seated),step(beat,seated),lower);
        return mix(standingArt,seatedArt,blend);
    }
    if((pose==7 && old==0)||(pose==0 && old==7)){
        // Align the smaller sleeping drawing to the resting lashes.
        float asleep=pose==7 ? fade:1.-fade;
        float neck=smoothstep(92.,118.,p.y);
        float2 shift=mix(float2(-5.8,-3.7)-.094*(p-float2(96,89)),
                         float2(-3.6,-2.0),neck);
        float2 awake=p-shift*asleep;
        float2 sleep=p+shift*(1.-asleep);
        float side=awake.x<96.?-1.:1.;
        float cuff=influence(awake,float2(96.+side*24.,137.),float2(22.,22.));
        awake+=float2(side*10.,10.)*cuff*asleep;
        float2 wh=float2(192.,208.);
        float4 standingArt=layer(art,0,awake/wh,in.local,u);
        float4 sleepingArt=layer(art,7,sleep/wh,in.local,u);
        float beat=mix(.54,.44,neck);
        return mix(standingArt,sleepingArt,smoothstep(beat-.065,beat+.065,asleep));
    }
    float4 prev=layer(art,old,in.uv,in.local,u);
    float4 next=layer(art,pose,in.uv,in.local,u);
    float single=smoothstep(.15,.85,fade);
    return mix(prev,next,single);
}
vertex Out plane(uint id [[vertex_id]]) {
    float2 p=float2(id==1?2.:0.,id==2?2.:0.);
    return {float4(p*2.-1.,0.,1.),float2(p.x,1.-p.y)*float2(192,208),float2(0)};
}
float star(float2 q){
    float2 v=abs(q);
    return 1.-smoothstep(.84,1.04,v.x+v.y+3.8*v.x*v.y);
}
fragment float4 extras(Out in [[stage_in]],constant Params &u [[buffer(0)]]){
    float2 p=turn(in.uv-float2(u.natural.x,0.),float2(96.,87.),-u.physics.w);
    float4 out=0.;
    float phase=u.body.w;
    int pose=int(u.mixin.x);
    float2 motion=float2(u.face.x*3.1+u.follow.x*1.25,-u.clock.y*1.68+u.clock.w*3.2-u.idle.x);
    float2 pivot=float2(96,104);
    float3 light=float3(1.,.96,1.);
    if(abs(u.touch.x)>.001) {
        float strength=abs(u.touch.x);
        float2 center=turn(u.touch.x<0.?float2(61,45):float2(131,41),pivot,u.face.z)+motion;
        float2 q=p-center;
        float halo=.43+.13*sin(u.clock.x*5.);
        out=paint(float3(.83,.68,1.),strength*halo*influence(q,float2(0),float2(19.,23.)));
        for(int i=0;i<3;i++){
            float2 z=q-float2(i==1?-11.:9.,-15.+i*11.+4.*sin(u.clock.x*3.+float(i)))-float2(0.,6.*strength);
            out=over(out,paint(light,star(z/6.)*strength));
            out=over(out,paint(float3(1.,.77,.39),star(z/3.8)*strength));
        }
    }
    float bt=u.effects.x;
    if(bt>0. && bt<1.) {
        float arrival=1.-smoothstep(0.,.39,bt), departure=smoothstep(.68,1.,bt);
        float flying=arrival+departure;
        float2 perch=turn(float2(131,29),pivot,u.face.z)+motion-float2(0.,4.);
        float2 center=perch+float2(arrival*45.-departure*82.,arrival*53.+departure*21.);
        center+=sin(flying*3.141593)*float2(9.*sin(bt*24.),-15.+3.*sin(bt*37.));
        float2 q=turn(p-center,float2(0),.13+.38*sin(23.*bt)*flying);
        q.x=abs(q.x);
        float flutter=.74+.24*sin(bt*34.+flying*9.)+.07*cos(bt*13.);
        float2 wing=float2(q.x/flutter,q.y);
        float2 top=turn(wing-float2(5.3,-3.3),float2(0),.79);
        float2 bottom=turn(wing-float2(4.4,2.1),float2(0),-.58);
        float edge=max(ellipse(top,float2(6.5,3.67)),ellipse(bottom,float2(4.78,3.35)));
        float inner=max(ellipse(top,float2(5.68,2.83)),ellipse(bottom,float2(4.,2.6)));
        float3 fill=mix(float3(.72,.65,.98),float3(1.,.81,.94),smoothstep(-4.,3.,q.y));
        fill=mix(fill,light,.94*max(ellipse(top-float2(3.,-.5),float2(1.55,1.06)),ellipse(bottom-float2(1.9,.3),float2(1.4,.88))));
        float3 ink=float3(.39,.28,.56);
        float4 insect=paint(mix(ink,fill,inner),edge);
        float stem=max(ellipse(q,float2(1.09,4.15)),lineWeight(q,float2(.3,-3.),float2(2.1,-6.),.42));
        insect=over(insect,paint(ink,stem));
        out=over(out,insect*smoothstep(.0,.07,bt)*(1.-smoothstep(.92,1.,bt)));
    }
    float breath=u.effects.y;
    if(breath>0. && breath<1.) {
        float h=sin(3.141593*breath);
        float2 mouth=turn(float2(96,99),pivot,u.face.z)+motion;
        float2 q=p-mouth-float2(-63.*breath,15.*h-6.*breath);
        float2 v=q/(.22+h);
        v.y+=.24*v.x+1.4*sin(v.x*.29+breath*9.);
        float w=smoothstep(-10.,13.,v.x);
        float d=length(float2(v.x*.76,v.y*(1.+1.85*w)))+.165*v.x;
        float3 violet=mix(float3(.59,.38,.91),float3(1.,.77,.99),1.-smoothstep(2.,6.,d));
        violet=mix(violet,light,1.-smoothstep(1.,3.7,d));
        out=paint(violet,(1.-smoothstep(6.,7.1,d))*min(1.,4.*h));
        for(int i=0;i<4;i++){
            float2 r=q-float2(7.*i-12.,(i%2==0?-1.:1.)*(8.+cos(4.*i)*4.))*h;
            out=over(out,paint(float3(.71,.52,.99),star(r/3.8)*h));
            out=over(out,paint(light,star(r/2.4)*h));
        }
    }
    if(u.effects.z>0.) {
        float2 q=p-float2(151.,59.)-motion;
        for(int i=0;i<3;i++){
            float2 ray=turn(float2(1,0),float2(0),-.53+i*.46);
            float2 tip=ray*(3.+u.effects.z*(i==1?11.:7.));
            out=over(out,paint(light,lineWeight(q,ray*3.,tip,1.86)*u.effects.z));
            out=over(out,paint(float3(1.,.71,.29),lineWeight(q,ray*3.,tip,1.03)*u.effects.z));
        }
    }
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
            float alpha=sin(v*3.14159)*smoothstep(.45,1.,u.body.z);
            out=over(out,paint(float3(1.),alpha*(1.-smoothstep(.27,.45,d))));
            out=over(out,paint(float3(.46,.35,.72),alpha*(1.-smoothstep(.10,.23,d))));
        }
    }
    return out;
}
