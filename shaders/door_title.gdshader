shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Title screen: the sealed door. The seal wakes, light runs out through the carvings, the leaves part on a hall.
// The plates hold one light per channel (square-root encoded): r cool light, g ember light, b glow of the carvings.
// `menu` runs evenly from 0 (sealed) to 1 (open). Driven by scripts/ui/door_title.gd.

uniform sampler2D leaf_tex : filter_linear_mipmap;
uniform sampler2D frame_tex : filter_linear_mipmap;
uniform sampler2D hall_tex : filter_linear_mipmap;
uniform sampler2D mask_tex : filter_linear_mipmap;   // white where the door stands in the frame
uniform vec2 res = vec2(1704.0, 786.0);   // pixels drawn
uniform float fit = 1.0;                  // under 1 on squarer screens, so the whole name stays in view
uniform float time_s = 0.0;
uniform float menu = 0.0;
uniform float pulse = 1.0;                // brightness of the ember

const float ASP = 2.1679;                 // shape of the plates
const vec3 COOL = vec3(.27,.41,.66);
const vec3 EMB = vec3(1.9,.60,.15);
const vec2 SEAL = vec2(0.,-.175);         // centre of the seal

float ss(float a, float b, float x) { x = clamp((x - a) / (b - a), 0.0, 1.0); return x * x * (3.0 - 2.0 * x); }  // also fine with a > b

float h1(vec2 p){ p=fract(p*vec2(.1031,.1030)); p+=dot(p,p.yx+33.33); return fract((p.x+p.y)*p.x); }
vec2 h2(vec2 p){ vec3 a=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973)); a+=dot(a,a.yzx+33.33); return fract((a.xx+a.yz)*a.zy); }
float h3(vec3 p){ p=fract(p*.1031); p+=dot(p,p.zyx+31.32); return fract((p.x+p.y)*p.z); }
float n3(vec3 p){ vec3 i=floor(p), f=fract(p); f=f*f*(3.-2.*f);
  return mix(mix(mix(h3(i),h3(i+vec3(1.,0.,0.)),f.x),mix(h3(i+vec3(0.,1.,0.)),h3(i+vec3(1.,1.,0.)),f.x),f.y),
             mix(mix(h3(i+vec3(0.,0.,1.)),h3(i+vec3(1.,0.,1.)),f.x),mix(h3(i+vec3(0.,1.,1.)),h3(i+vec3(1.,1.,1.)),f.x),f.y),f.z); }
float fbm(vec3 p){ return n3(p)*.55+n3(p*2.1+7.)*.28+n3(p*4.3+3.)*.17; }
vec3 aces(vec3 c){ return clamp((c*(2.51*c+.03))/(c*(2.43*c+.59)+.14),0.,1.); }

// ---- the shard: 16 hand-placed facets, traced with up to 6 inner bounces
const vec4 PL[16] = {
  vec4( .978, .060, .199,.285), vec4( .315,-.050, .948,.325), vec4(-.587, .080, .806,.275), vec4(-.966,-.040,-.255,.315),
  vec4(-.400, .050,-.915,.295), vec4( .633,-.070,-.771,.335),
  vec4( .770, .360, .527,.395), vec4(-.577, .500, .646,.475), vec4(-.692, .300,-.656,.290), vec4( .435, .620,-.653,.640),
  vec4( .515,-.300, .803,.315), vec4(-.937,-.260, .231,.300), vec4(-.103,-.400,-.911,.432),
  vec4( .820,-.480,-.312,.560), vec4( .560, .700, .443,.720), vec4(-.300,-.180, .937,.300)};
mat3 rotY(float a){ float c=cos(a),s=sin(a); return mat3(vec3(c,0.,-s), vec3(0.,1.,0.), vec3(s,0.,c)); }
vec3 shardEnv(vec3 d, float fl){
  float y=d.y;
  vec3 c=mix(vec3(.010,.013,.022),vec3(.05,.085,.15),ss(-.2,.9,y));
  c+=vec3(.55,.80,1.25)*(.75+4.*fl)*ss(.86,.985,dot(d,normalize(vec3(-.62,.60,.50))));
  c+=vec3(.30,.44,.75)*(.55+2.*fl)*ss(.93,.99,dot(d,normalize(vec3(.80,.28,.42))));
  c+=vec3(.55,.20,.06)*.45*ss(-.35,-1.,y);
  c+=vec3(.20,.32,.55)*.35*ss(.22,.0,abs(y-.04+.1*sin(d.x*5.)))*ss(.1,-.8,d.z);
  return c; }
vec3 shardCore(vec3 p, float t){            // fire caught in the crystal
  float r=length(p.xz*vec2(1.,1.15)+.035*vec2(sin(p.y*5.+t*.7),cos(p.y*4.3-t*.5)));
  float env=exp(-r*r*95.)*ss(1.02,.15,abs(p.y+.06));
  float n=fbm(vec3(p.x*7.,p.y*4.2-t*.42,p.z*7.));
  float g=env*(.35+2.1*n*n);
  return vec3(1.,.13,.010)*g*2.1+vec3(1.,.42,.08)*g*g*2.6; }
vec4 shard(vec2 q, float ang, float tilt, float t, float pw, float fl, int bounces){
  // q: local coords, crystal spans about -1..1 in y. returns rgb, coverage
  mat3 R=rotY(ang); float ct=cos(tilt),st=sin(tilt); mat3 X=mat3(vec3(ct,st,0.), vec3(-st,ct,0.), vec3(0.,0.,1.)); mat3 M=X*R; mat3 I=transpose(M);
  vec3 ro=I*vec3(q,3.), rd=I*vec3(0,0,-1);
  float a=-1e9,b=1e9,a2=-1e9; vec3 n=vec3(0.);
  for(int i=0;i<16;i++){ float dn=dot(PL[i].xyz,rd), dd=PL[i].w-dot(PL[i].xyz,ro); float s=dd/dn;
    if(dn<0.){ if(s>a){a2=a;a=s;n=PL[i].xyz;} else a2=max(a2,s); } else b=min(b,s); }
  float px=1.6/(res.y*.2);
  float cov=ss(-px,px*1.5,b-a); if(cov<=0.) return vec4(0.);
  vec3 p=ro+rd*a; n=normalize(n);
  float edge=exp(-max(a-a2,0.)*130.);
  // worn surface
  vec3 wob=vec3(n3(p*9.),n3(p*9.+5.),n3(p*9.+9.))-.5; vec3 wf=vec3(n3(p*38.),n3(p*38.+5.),n3(p*38.+9.))-.5;
  vec3 ns=normalize(n+wob*.085+wf*.035);
  float F=.045+.955*pow(1.-clamp(dot(-rd,ns),0.,1.),5.);
  vec3 col=F*shardEnv(M*reflect(rd,ns),fl)*2.2;
  col+=edge*(vec3(.24,.34,.55)*(.25+2.*fl)+vec3(1.,.40,.10)*.75*pw)*(.15+1.3*n3(p*22.)*n3(p*7.));
  vec3 thr=vec3(1.-F); rd=refract(rd,ns,1./1.62); ro=p+rd*.0015;
  for(int k=0;k<bounces;k++){
    b=1e9; vec3 m=vec3(0.,1.,0.);
    for(int i=0;i<16;i++){ float dn=dot(PL[i].xyz,rd); if(dn>0.){ float s=(PL[i].w-dot(PL[i].xyz,ro))/dn; if(s<b){b=s;m=PL[i].xyz;} } }
    b=max(b,0.); vec3 g=vec3(0.); float j=h3(vec3(q*91.,float(k)));
    for(int s=0;s<5;s++) g+=shardCore(ro+rd*b*(float(s)+j)/5.,t);
    col+=thr*g*b*pw*1.05;
    // healed fractures: thin veils that catch the fire
    for(int s=0;s<3;s++){ vec3 fn=normalize(vec3(s==0?.6:-.3,s==1?.75:.3,s==2?-.8:.55)); float w=(.05*float(s)-.04-dot(fn,ro))/dot(fn,rd);
      if(w>0.&&w<b){ vec3 z=ro+rd*w; float v=ss(.54,.74,fbm(z*vec3(7.,4.,7.)+float(s)*9.)); col+=thr*v*(vec3(1.,.40,.10)*.13*pw+vec3(.2,.3,.45)*.025*(1.+4.*fl)); } }
    thr*=exp(-b*vec3(.55,2.9,6.5));
    p=ro+rd*b; m=normalize(m); vec3 w2=vec3(n3(p*9.),n3(p*9.+5.),n3(p*9.+9.))-.5; vec3 mi=-normalize(m+w2*.07);
    float c=clamp(dot(-rd,mi),0.,1.); vec3 rr=refract(rd,mi,1.62); float Fr=1.;
    if(dot(rr,rr)>.5){ Fr=.045+.955*pow(1.-c,5.); col+=thr*(1.-Fr)*shardEnv(M*rr,fl)*.75; }
    thr*=Fr; if(max(thr.r,thr.g)<.02) break; rd=reflect(rd,mi); ro=p+rd*.0015;
    if(k==bounces-1) col+=thr*vec3(.9,.20,.03)*.14*pw;
  }
  return vec4(col,cov); }

vec4 shardAA(vec2 q,float ang,float tilt,float t,float pw,float fl,int b,float px){ vec4 a=shard(q+px*vec2(.25,.12),ang,tilt,t,pw,fl,b), c=shard(q-px*vec2(.25,.12),ang,tilt,t,pw,fl,b); float w=a.a+c.a; return w<=0.?vec4(0.):vec4((a.rgb*a.a+c.rgb*c.a)/w,w*.5); }
// sparks carried on the wind
vec3 sparks(vec2 p, float t, vec2 wind, float scale, float seed, float amt){
  vec2 g=(p-wind*t)*scale; vec2 id=floor(g); vec2 f=fract(g)-.5; vec2 r=h2(id+seed*17.); vec3 c=vec3(0.);
  if(r.x<amt){ vec2 of=(h2(id+seed*31.)-.5)*.6; of+=.10*vec2(sin(t*1.7+r.y*30.),cos(t*1.3+r.x*90.)); vec2 d=f-of; float a=atan(wind.y,wind.x); d=mat2(vec2(cos(a),-sin(a)), vec2(sin(a),cos(a)))*d; d.x*=.45;
    float tw=.55+.45*sin(t*(3.+5.*r.y)+r.y*40.); float s=.0006+.0011*r.y; float L=dot(d,d); c=vec3(1.,.36,.08)*(s/(L+.00012)*.32)*tw*ss(.022,.0,L); }
  return c; }
vec3 plate(sampler2D s, vec2 uv, float lod){ vec2 u=abs(mod(uv+1.,2.)-1.); return textureLod(s,vec2(u.x,1.-u.y),lod).rgb; }  // mirrored edges
vec2 at(vec2 p){ return vec2(p.x/ASP,p.y)+.5; }
float veil(vec2 p,float t){ return fbm(vec3(p*3.1+vec2(t*.05,-t*.09),t*.06)); }

void fragment() {
  vec2 fc=UV*res;
  float h=res.y*fit;                           // pixels in one height unit
  vec2 p=vec2((UV.x-.5)*res.x/res.y,.5-UV.y)/fit;   // height units, y up
  float t=time_s, m=menu;
  float lod=max(0.,log2(945./h));
  float lit=ss(0.,.34,m), op=ss(.30,1.,m); op=op*op*(3.-2.*op);
  float zoom=1.012+.004*sin(t*.2)+.030*op;
  float shake=ss(.28,.4,m)*(1.-ss(.75,1.,m))*.0022; p+=shake*vec2(sin(t*71.),sin(t*83.));
  vec2 q=p/zoom; float ax=abs(q.x);
  float fl=.92+.08*sin(t*2.1)*sin(t*1.3+2.); float rr=length(q-SEAL);
  float idle=.045+.030*sin(t*.9);
  // light runs outward through the carvings when the seal wakes
  float woke=step(.001,m)*(1.-ss(.9,1.,lit));
  float front=exp(-pow(abs(lit*1.25-rr)*9.,2.))*woke;
  float hole=plate(mask_tex,at(q),0.).r;
  float o1=op*.60;                             // how far each leaf has moved
  vec3 c;
  if(ax<o1){                                   // the hall behind
    vec2 hq=vec2(q.x,q.y+.175)*.80/(1.12-.12*op);
    vec2 hu=vec2(hq.x/1.05,hq.y*ASP/1.05)*.86+.5;
    vec3 a=plate(hall_tex,hu,1.6)*.5+plate(hall_tex,hu,3.6)*.5; a*=a;
    float v=veil(q*1.4,t), dd=length((q-vec2(0.,-.115))*vec2(1.,1.25));
    c=COOL*a.r*.05+EMB*min(a.g,.55)*.62*fl+vec3(1.7,.62,.18)*min(a.b,.5)*.42*fl;
    c+=vec3(1.,.27,.045)*(.05+.16*v)*(.35+exp(-dd*3.2)); c+=vec3(1.,.42,.10)*.34*exp(-dd*dd*26.)*fl;
    c*=op*mix(.50,.62,ss(.2,.6,ax))*vec3(1.,.86,.72);
  } else {                                     // the two leaves
    vec2 lq=vec2(q.x-sign(q.x)*o1,q.y); float lr=length(lq-SEAL);
    float gl=mix(idle+.05*exp(-lr*lr*30.),1.,ss(0.,.10,lit*1.25-lr))+1.2*exp(-pow(abs(lit*1.25-lr)*9.,2.))*woke; gl*=1.-.55*op;
    vec3 a=plate(leaf_tex,at(lq),lod); a*=a;
    c=COOL*a.r*.24+EMB*a.g*mix(.13,.60,ss(.06,.17,lr))*pulse*fl*(1.-op)+vec3(1.9,.47,.08)*a.b*3.1*gl*fl+vec3(1.4,.45,.1)*.10*op*exp(-(ax-o1)*9.);
    c*=mix(1.,ss(.62,.50,ax)*.75+.25,.8)*mix(1.,.55,op);
  }
  c*=1.-.65*ss(.10,.155,q.y)*hole;             // shadow under the lintel
  // the frame, with the name cut into it
  vec3 f=plate(frame_tex,at(q),lod); f*=f;
  float tl=mix(.035+.022*sin(t*.9),1.,ss(0.,.12,lit*1.35-rr))+front;
  float rim=op*exp(-max(ax-.62,0.)*7.)*ss(.60,.63,ax)*ss(.17,.13,q.y);
  vec3 fr=COOL*f.r*.24+EMB*f.g*.62*pulse*fl*(.55+.8*op)+vec3(1.9,.50,.09)*f.b*2.9*tl*fl+rim*vec3(.55,.17,.04)*f.r*.8;
  c=mix(fr,c,hole);
  // the shard in its socket, then gone as the door parts
  float gs=.168, ga=1.-ss(.22,.40,m), boost=1.+1.6*ss(0.,.25,m);
  vec2 gd=(p-SEAL*zoom)/gs*vec2(.80,1.);
  c+=vec3(1.,.36,.085)*(.13*exp(-length(gd*vec2(1.,.75))*1.5))*pulse*ga*boost;
  if(ga>0.&&abs(gd.x)<.62&&abs(gd.y)<1.15){
    vec2 gq=gd-vec2(.06,-.08); c*=1.-.45*ga*exp(-dot(gq,gq*vec2(5.,1.1)));
    vec4 g=shardAA(gd,2.05+.14*sin(t*.35),0.,t,pulse*boost,0.,6,1./(h*gs)); c=mix(c,g.rgb*1.4,g.a*ga); }
  c*=1.-.62*(1.-ss(0.,.2,m))*ss(-.30,-.44,p.y)*exp(-p.x*p.x*9.);   // quiet space for the prompt
  // dust and sparks
  c+=(sparks(p,t,vec2(.012,.030),8.,1.,.20)+sparks(p,t,vec2(-.010,.045),13.,2.,.18)*.6)*(.25+.75*m)*ss(1.1,.2,length(p-SEAL));
  float dst=ss(.30,.45,m)*(1.-ss(.7,1.,m)); c+=vec3(.30,.20,.14)*dst*.20*veil(q*2.3+vec2(0.,t*.4),t*3.)*exp(-pow(abs(ax-o1)*5.,2.));
  c*=mix(.16,1.,ss(1.30,.35,length((p-vec2(0.,-.02))*vec2(.82,1.12))));
  c*=ss(.545,mix(.38,.49,ss(.75,1.,fit)),abs(p.y));                  // squarer screens see past the plates: let that fall into shadow
  c=pow(aces(c),vec3(1./2.2)); c+=(h1(fc+fract(t)*61.)-.5)*.014;   // a little grain hides banding
  COLOR=vec4(c,1.);
}
