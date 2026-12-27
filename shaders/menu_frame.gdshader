shader_type canvas_item;
render_mode unshaded;
// In-game menus: a stone doorway in the look of the title screen (door_title.gdshader), at any size.
// A lintel carries the menu's name, two jambs stand under it, and the ember hall lies behind the text.
// All rectangles are x0, y0, x1, y1 in interface units. Driven by scripts/ui/menu_frame.gd.

uniform sampler2D stone_tex : filter_linear_mipmap;    // r cool light, g ember light (square-root encoded), b cracks
uniform sampler2D hall_tex : filter_linear_mipmap;
uniform vec2 size = vec2(1280.0, 720.0);
uniform vec4 lintel = vec4(0.0, 0.0, 1280.0, 72.0);
uniform vec4 door = vec4(40.0, 72.0, 1240.0, 720.0);
uniform float jamb = 34.0;
uniform float sill = 0.0;          // height of the step under the door; 0 when it runs off the screen
uniform float wall = 1.0;          // 1: brick wall around it, 0: the world shows around it
uniform float hush = 1.0;          // 1: hall kept dark for small text, 0: as bright as the title menu
uniform vec4 name_at = vec4(0.0);  // middle x, y and half width, half height of the glowing name
uniform float time_s = 0.0;

const vec3 COOL = vec3(.27,.41,.66);
const vec3 EMB = vec3(1.9,.60,.15);

float ss(float a, float b, float x) { x = clamp((x - a) / (b - a), 0.0, 1.0); return x * x * (3.0 - 2.0 * x); }
float h1(vec2 p){ p=fract(p*vec2(.1031,.1030)); p+=dot(p,p.yx+33.33); return fract((p.x+p.y)*p.x); }
vec2 h2(vec2 p){ vec3 a=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973)); a+=dot(a,a.yzx+33.33); return fract((a.xx+a.yz)*a.zy); }
vec3 aces(vec3 c){ return clamp((c*(2.51*c+.03))/(c*(2.43*c+.59)+.14),0.,1.); }
vec2 mirror(vec2 u){ return abs(mod(u + 1.0, 2.0) - 1.0); }
vec3 grain(vec2 p){ vec3 a = textureLod(stone_tex, mirror(p / 400.0), 0.0).rgb; return vec3(a.rg * a.rg, a.r); }   // z: relief
float crack(vec2 p){ return textureLod(stone_tex, mirror(p / vec2(760.0, 620.0)), 0.0).b; }

// A dressed stone: worn bevel, lit cool from above and by embers from below, with an optional cut line inside it.
// `cool` and `warm` are the light on its face, `lip` the embers on its lower edge. Returns light and coverage.
vec4 block(vec2 p, vec4 r, float bevel, float line, float cool, float warm, float lip, vec3 g){
  float l=p.x-r.x, rr=r.z-p.x, t=p.y-r.y, b=r.w-p.y;
  float d=min(min(l,rr),min(t,b));
  float e=d+clamp((g.z-.62)*11.,-1.6,1.6);
  float cov=ss(-.6,.6,e);
  if(cov<=0.) return vec4(0.);
  if(e<bevel){
    float m=1.-.4*e/bevel;
    if(t<=d) cool+=.34*m;
    else if(b<=d){ cool*=.4; warm=warm*1.6+lip*m; }
    else { cool+=.07*m; warm*=1.25; }
  } else if(line>0.){
    float q=abs(d-line);
    float cut=ss(1.9,.6,q);
    cool*=1.-.8*cut; warm*=1.-.8*cut;
    if(d>line){ float hi=ss(3.4,2.2,q)*ss(1.4,2.2,q); if(b<=d) cool+=.10*hi; else if(t<=d) warm+=.10*hi; }
  }
  return vec4(COOL*g.x*cool+EMB*g.y*warm, cov); }

vec3 sparks(vec2 p, float t, vec2 wind, float scale, float seed, float amt){
  vec2 g=(p-wind*t)*scale; vec2 id=floor(g); vec2 f=fract(g)-.5; vec2 r=h2(id+seed*17.); vec3 c=vec3(0.);
  if(r.x<amt){ vec2 of=(h2(id+seed*31.)-.5)*.6; of+=.10*vec2(sin(t*1.7+r.y*30.),cos(t*1.3+r.x*90.)); vec2 d=f-of; float a=atan(wind.y,wind.x); d=mat2(vec2(cos(a),-sin(a)), vec2(sin(a),cos(a)))*d; d.x*=.45;
    float tw=.55+.45*sin(t*(3.+5.*r.y)+r.y*40.); float s=.0006+.0011*r.y; float L=dot(d,d); c=vec3(1.,.36,.08)*(s/(L+.00012)*.32)*tw*ss(.022,.0,L); }
  return c; }

void fragment() {
  vec2 p=UV*size;
  float t=time_s, fl=.92+.08*sin(t*2.1)*sin(t*1.3+2.);
  vec3 c=vec3(0.); float a=0.;
  vec3 g=grain(p);
  float out_x=max(door.x-p.x,p.x-door.z);         // distance outside the opening, to either side
  float foot=door.w+sill;
  bool under=p.y>lintel.w-2.;
  if(out_x<0.&&p.y>=lintel.w-4.&&p.y<door.w){      // the hall behind the door
    vec2 dh=vec2(door.z-door.x,door.w-door.y);
    vec2 q=(p-vec2((door.x+door.z)*.5,door.y+dh.y*.50))/max(dh.y,dh.x*.46);
    vec2 hu=vec2(q.x*.46,q.y)*.92+.5;
    vec3 h=textureLod(hall_tex,mirror(hu),hush*3.2).rgb; h*=h;
    float dd=length((q-vec2(0.,.03))*vec2(1.,1.25));
    c=COOL*h.r*.05+EMB*min(h.g,mix(.55,.22,hush))*.62*fl+vec3(1.7,.62,.18)*min(h.b,.5)*.42*fl;
    c+=vec3(1.,.27,.045)*.125*(.35+exp(-dd*3.2))+vec3(1.,.42,.10)*.30*exp(-dd*dd*26.)*fl;
    c*=mix(.50,.075,hush)*vec3(1.,.86,.72);
    c+=vec3(.0065,.0042,.0040)*hush;
    float edge=min(-out_x,min(p.y-lintel.w,(door.w-p.y)*mix(1.,3.,step(sill,.5))));
    c*=.35+.65*ss(0.,26.,edge);
    c+=vec3(1.,.30,.05)*.030*exp(-max(-out_x,0.)/16.)*fl;    // the jambs glow where the hall lights them
    a=1.;
  } else {
    if(wall>.5){                                   // courses of brick, as on the title
      float row=floor(p.y/74.); float bx=p.x/168.+.5*mod(row,2.)+.13*h1(vec2(row,3.));
      vec2 id=vec2(floor(bx),row); vec2 f=vec2(fract(bx)*168.,fract(p.y/74.)*74.);
      vec4 b=block(f,vec4(2.5,2.5,165.5,71.5),4.,0.,.15+.07*h1(id),.0,.05+.30*exp(-max(out_x-jamb,0.)/110.),g);
      c=b.rgb*b.a+COOL*g.x*.012;
      c*=1.-.75*crack(p*.8+vec2(90.,40.));
      c*=mix(.35,1.,ss(size.x*.62,size.x*.2,abs(p.x-size.x*.5)));
      a=1.;
    }
    // soft shadow the doorway throws around itself
    float sx=max(door.x-jamb-p.x,p.x-door.z-jamb), sy=max(lintel.y-p.y,p.y-foot);
    float lx=max(lintel.x-p.x,p.x-lintel.z);
    float dl=length(max(vec2(lx,max(lintel.y-p.y,p.y-lintel.w-10.)),0.)), dj=length(max(vec2(sx,sy),0.));
    float shade=.80*exp(-min(dl,dj)/20.);
    c*=1.-shade; a=max(a,shade);
    // jambs, in three or four long stones
    if(under&&out_x>=-1.&&out_x<jamb&&p.y<foot){
      float hgt=112.; float k=floor((p.y-lintel.w)/hgt);
      float x0=p.x<door.x?door.x-jamb:door.z;
      float y0=lintel.w-6.+k*hgt+(k>0.?6.:0.);
      float warm=.05+.85*exp(-max(out_x,0.)/9.)*fl+.16*exp(-pow((out_x-jamb*.62)/5.,2.));
      vec4 j=block(p,vec4(x0,y0,x0+jamb,min(lintel.w+(k+1.)*hgt-2.5,foot)),3.,0.,.15+.05*h1(vec2(k,x0)),warm,.75,g);
      c=mix(vec3(0.),j.rgb,j.a);
      c*=1.-.8*crack(p+vec2(300.,120.));
      c*=mix(.35,1.,ss(0.,24.,p.y-lintel.w)); a=1.;  // shadow of the lintel
    }
    if(sill>0.&&p.y>=door.w&&p.y<foot&&out_x<jamb+8.){
      vec4 j=block(p,vec4(door.x-jamb-8.,door.w,door.z+jamb+8.,foot),4.,0.,.13,.10+.55*exp(-(p.y-door.w)/5.)*step(out_x,0.)*fl,.75,g);
      c=mix(c,j.rgb,j.a); a=max(a,j.a);
    }
  }
  // the lintel, with light from the name running into the stone
  if(p.y>lintel.y-2.&&p.y<lintel.w+2.&&p.x>lintel.x-2.&&p.x<lintel.z+2.){
    vec2 nd=max(abs(p-name_at.xy)-name_at.zw,0.);
    float near=exp(-length(nd)/30.);
    float mid=ss(1.,.0,abs(p.x-(door.x+door.z)*.5)/max((door.z-door.x)*.62,1.));
    vec4 s=block(p,lintel,4.5,9.,.21,.045+.50*near*fl+.05*mid,.75,g);
    float low=ss(9.,0.,lintel.w-p.y)*mid;
    s.rgb+=EMB*g.y*1.15*low*fl;
    s.rgb*=1.-.85*crack(p+vec2(40.,210.));
    c=mix(c,s.rgb,s.a); a=max(a,s.a);
  }
  if(a>.99){
    vec2 q=vec2(p.x-size.x*.5,size.y*.5-p.y)/size.y;
    c+=(sparks(q,t,vec2(.012,.030),8.,1.,.20)+sparks(q,t,vec2(-.010,.045),13.,2.,.18)*.6)*mix(.85,.15,hush)*(out_x<0.?1.:.45);
  }
  c=pow(aces(c),vec3(1./2.2)); c+=(h1(floor(p*2.)+fract(t)*61.)-.5)*.012*a;
  COLOR=vec4(c,a*COLOR.a);
}
