// theme.c: composes the title screen's music, "The Lone Knight", from nothing but
// math. It's an original tune, so there is no license to keep and nobody to credit.
//
// It uses FM synthesis, the way the Sega Genesis sound chip made its brass, bells
// and slap bass: one wave wobbles another, and the wobble becomes the tone.
//
// It writes two files:
//   title_prologue  16 seconds that build up to the logo landing, plus 4 of echo
//   title_loop      32 seconds that repeat forever while the title is up
// The loop has no gap because every note is drawn onto a CIRCLE of samples: a note
// or an echo that runs past the end carries on at the beginning.
//
// To change the music, edit this file and run Tools/title_music/build.sh.
// The pictures follow the beat, so if you move a drum hit in the prologue, move its
// cue in Screens/TitlePrologue.swift too.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#define SR 44100
#define TAU 6.283185307179586
typedef struct { double *l,*r; } Bus;
static int N; static double S16; static Bus dry,wet;   // S16 = seconds per 16th
static unsigned rs=12345; static double rnd(void){rs=rs*1664525u+1013904223u;return rs/2147483648.0-1;}
static double hz(double m){return 440*pow(2,(m-69)/12);}
static void put(int i,double v,double pan,double send){
  i%=N; double L=v*sqrt((1-pan)/2)*1.414,R=v*sqrt((1+pan)/2)*1.414;
  dry.l[i]+=L;dry.r[i]+=R;wet.l[i]+=L*send;wet.r[i]+=R*send;}
static double env(double t,double d,double a,double dec,double sus,double rel){
  double e=t<a?t/a:sus+(1-sus)*exp(-(t-a)/dec);
  if(t>d)e*=exp(-(t-d)/rel); return e;}
enum{BRASS,LEAD,BELL,HARP,BASS,STR,SQ,FLUTE};
// Play one note: start and length in 16ths, pitch as a MIDI number.
static void note(int p,double at,double len,double m,double vel,double pan){
  double d=len*S16,f=hz(m),tail=p==BELL?1.6:p==HARP?.9:p==STR?.7:.3,p1=0,p2=0,p3=0,fb=0;
  int s=(int)lround(at*S16*SR),n=(int)((d+tail)*SR); double send=.25;
  for(int i=0;i<n;i++){ double t=(double)i/SR,v=0,e;
    double vib=(p==LEAD||p==FLUTE||p==STR)?1+.0045*fmin(1,fmax(0,(t-.22)/.25))*sin(TAU*5.4*t):1, dt=f*vib/SR;
    p1+=dt;p2+=dt*1.004;p3+=dt*.996;
    switch(p){
    case BRASS:{ e=env(t,d,.025,.25,.72,.07); double x=e*(2.1-.9*fmin(1,t*3));
      v=e*(sin(TAU*p2+x*sin(TAU*p2))+sin(TAU*p3+x*sin(TAU*p3)))*.5; send=.3;break;}
    case LEAD:{ e=env(t,d,.012,.4,.75,.08);
      fb=sin(TAU*p1+.55*fb); v=e*(.75*sin(TAU*p2+1.7*e*fb)+.35*sin(TAU*2*p3+.8*fb)); send=.38;break;}
    case FLUTE:{ e=env(t,d,.05,.5,.85,.12);
      v=e*(sin(TAU*p1+.45*sin(TAU*p1))+.22*sin(TAU*2*p2)+.07*sin(TAU*3*p1)); send=.5;break;}
    case BELL:{ e=env(t,d,.002,.55,0,.5);
      v=e*(sin(TAU*p1+1.6*e*sin(TAU*3.5*p1))+.3*sin(TAU*2*p2)); send=.5;break;}
    case HARP:{ e=env(t,d,.002,.28,0,.25); v=e*sin(TAU*p1+1.5*e*e*sin(TAU*2*p1)); send=.4;break;}
    case BASS:{ e=env(t,d,.004,.22,.55,.04);
      double x=.9+2.6*exp(-t/.07); v=e*(sin(TAU*p1+x*sin(TAU*p1))+.35*sin(TAU*p1)); send=.04;break;}
    case STR:{ e=env(t,d,.16,1,.9,.28); for(int h=1;h<=8&&f*h<9000;h++)
      v+=(sin(TAU*h*p1)+sin(TAU*h*p2*1.002)+sin(TAU*h*p3*.998))/pow(h,1.25); v*=e*.28; send=.45;break;}
    case SQ:{ e=env(t,d,.003,.12,.35,.03); for(int h=1;h<=9&&f*h<14000;h+=2)v+=sin(TAU*h*p1)/h; v*=e*.7; send=.3;break;}
    }
    if(i>n-400)v*=(n-i)/400.;
    put(s+i,v*vel,pan,send);
  }}
enum{KICK,SNARE,HAT,OPEN,CRASH,TOM,TIMP};
static void drum(int k,double at,double vel,double q){
  int s=(int)lround(at*S16*SR); double T[]={.35,.3,.06,.28,2.2,.45,1.6}; int n=T[k]*SR; double ph=0,lp=0,lo=0;
  for(int i=0;i<n;i++){double t=(double)i/SR,v=0,w=rnd(),hp=w-lp;lp+=.45*(w-lp);lo+=.22*(w-lo);
    if(k==KICK){ph+=(46+150*exp(-t/.028))/SR;v=1.15*sin(TAU*ph)*exp(-t/.12)+hp*.25*exp(-t/.004);}
    if(k==SNARE){ph+=(175+90*exp(-t/.02))/SR;v=.6*sin(TAU*ph)*exp(-t/.06)+(.55*w+.3*hp)*exp(-t/.085);}
    if(k==HAT)v=hp*exp(-t/.018); if(k==OPEN)v=hp*exp(-t/.09); if(k==CRASH)v=(.6*hp+.25*lo)*exp(-t/.6);
    if(k==TOM){ph+=(q+q*.7*exp(-t/.05))/SR;v=sin(TAU*ph)*exp(-t/.15)+lo*.3*exp(-t/.02);}
    if(k==TIMP){ph+=q*(1+.05*exp(-t/.05))/SR;v=(sin(TAU*ph)+.45*sin(TAU*1.5*ph)*exp(-t/.2)+.25*sin(TAU*1.99*ph)*exp(-t/.3))*exp(-t/.5)+lo*.5*exp(-t/.015);}
    if(i>n-300)v*=(n-i)/300.;
    put(s+i,v*vel,k==HAT||k==OPEN?.25:k==CRASH?-.2:0,k==SNARE?.22:k>=CRASH?.3:.02);}}
// Tunes are written as text: "D5:6 A4:2 -:4" means note:length in 16ths.
static double pitch(const char*s){int b[]={9,11,0,2,4,5,7};int m=b[s[0]-'A'],i=1;
  if(s[i]=='#'){m++;i++;}else if(s[i]=='b'){m--;i++;} return m+12*(s[i]-'0'+1);}
static void tune(int p,double at,const char*t,double tr,double vel,double pan){
  char b[4096];strcpy(b,t);for(char*k=strtok(b," ");k;k=strtok(0," ")){
    double len=atof(strchr(k,':')+1); if(k[0]!='-')note(p,at,len*.94,pitch(k)+tr,vel,pan); at+=len;}}
// A chord is a bass root plus three voices, all MIDI numbers.
typedef struct{int r,a,b,c;}Ch;
static void finish(const char*fn,double gain){
  // Echo in time with the beat, crossing left to right, then a small hall.
  // Two laps of the circle so the echoes at the start already contain the end.
  int D=(int)lround(3*S16*SR); double*el=calloc(N,8),*er=calloc(N,8);
  for(int pass=0;pass<4;pass++)for(int i=0;i<N;i++){int j=(i-D+N)%N;
    el[i]=wet.l[j]*.6+er[j]*.36; er[i]=wet.r[j]*.6+el[j]*.36;}
  double*hl=calloc(N,8),*hr=calloc(N,8); int c[2][4]={{1557,1791,2053,2371},{1613,1847,2111,2437}};
  for(int ch=0;ch<2;ch++)for(int k=0;k<4;k++){double*y=calloc(N,8),lp=0;int q=c[ch][k];double*x=ch?wet.r:wet.l;
    for(int pass=0;pass<2;pass++)for(int i=0;i<N;i++){int j=(i-q+N)%N;lp+=.45*(y[j]-lp);y[i]=x[i]+.83*lp;}
    for(int i=0;i<N;i++)(ch?hr:hl)[i]+=y[(i-700+N)%N]*.13; free(y);}
  double*o[2]={malloc(N*8),malloc(N*8)},pk=0,sq=0;
  for(int i=0;i<N;i++){o[0][i]=dry.l[i]+el[i]*.55+hl[i];o[1][i]=dry.r[i]+er[i]*.55+hr[i];sq+=o[0][i]*o[0][i]+o[1][i]*o[1][i];}
  double g=gain/sqrt(sq/(2*N));
  short*w=malloc(N*4);int hot=0;double q2=0;
  for(int i=0;i<N;i++)for(int ch=0;ch<2;ch++){double x=o[ch][i]*g,a=fabs(x);
    if(a>.6){hot++;a=.6+.3*tanh((a-.6)/.3);x=x<0?-a:a;} if(a>pk)pk=a;q2+=x*x;w[2*i+ch]=lrint(x*32767);}
  FILE*f=fopen(fn,"wb");int u;short h;
  fwrite("RIFF",1,4,f);u=36+N*4;fwrite(&u,4,1,f);fwrite("WAVEfmt ",1,8,f);u=16;fwrite(&u,4,1,f);h=1;fwrite(&h,2,1,f);h=2;fwrite(&h,2,1,f);
  u=SR;fwrite(&u,4,1,f);u=SR*4;fwrite(&u,4,1,f);h=4;fwrite(&h,2,1,f);h=16;fwrite(&h,2,1,f);fwrite("data",1,4,f);u=N*4;fwrite(&u,4,1,f);fwrite(w,4,N,f);fclose(f);
  printf("%s: %.3f s, peak %.1f dB, loudness (RMS) %.1f dB, samples softened %.2f%%, seam jump %d vs typical %d\n",fn,(double)N/SR,20*log10(pk),10*log10(q2/(2*N)),50.*hot/N,abs(w[0]-w[2*(N-1)]),abs(w[2000]-w[1998]));}
static void start(double bpm,int bars){S16=60/bpm/4;N=(int)lround(bars*16*S16*SR);
  dry.l=calloc(N,8);dry.r=calloc(N,8);wet.l=calloc(N,8);wet.r=calloc(N,8);}

// ---- The Lone Knight, 240 BPM ----
// At this speed one bar lasts exactly ONE SECOND, so "bar 12" and "12 seconds
// in" are the same thing. That's what keeps the prologue's pictures in step.
#define VERSE "A4:4 C5:4 E5:8 D5:2 C5:2 A4:12 G4:4 C5:4 G5:8 F5:2 E5:2 D5:12 E5:4 A5:4 C6:6 B5:2 A5:4 F5:4 C5:8 D5:4 F5:4 A5:6 G5:2 G#5:8 E5:8"
#define CHORUS "A5:6 G5:2 F5:4 C5:4 B5:6 A5:2 G5:4 D5:4 C6:6 B5:2 A5:8 G5:4 E5:4 C5:8 A5:4 C6:4 F5:8 G5:4 B5:4 D6:8 E6:4 D6:4 B5:4 G#5:4 E5:12 -:4"
static const Ch V[8]={{33,57,60,64},{29,57,60,65},{36,55,60,64},{31,55,59,62},{33,57,60,64},{29,57,60,65},{38,57,62,65},{28,56,59,64}},
                R[8]={{29,57,60,65},{31,55,59,62},{33,57,60,64},{36,55,60,64},{29,57,60,65},{31,55,59,62},{28,56,59,64},{28,56,59,64}};
static void harp(Ch c,double t,double v){int h[8]={c.a,c.b,c.c,c.a+12,c.b+12,c.a+12,c.c,c.b};for(int i=0;i<8;i++)note(HARP,t+i*2,3,h[i]+12,v,sin(i*.8)*.6);}
// The prologue: the lonely half of the tune at half speed, one chord every two
// bars. It ends where the loop begins. The last four bars only hold echoes.
static void prologue(void){ start(240,20);
  for(int k=0;k<8;k++){Ch c=V[k];double t=k*32;int mid=k==4||k==5;
    double w=k<2?.05:k<4?.075:mid?.09:.05;
    for(int v=0;v<3;v++)note(STR,t,31,(&c.a)[v],w,v-1);
    note(STR,t,31,c.r+12,w*1.2,0); note(BELL,t,16,c.a+24,.09,.4);
    if(k>=1&&k<6){harp(c,t,.05+.015*k);harp(c,t+16,.05+.015*k);}
    if(k>=2&&k<6)drum(TIMP,t,.3,hz(c.r+12)),drum(TIMP,t+24,.2,hz(c.r+12));
    if(mid)for(int b=0;b<2;b++){double u=t+b*16;for(int i=0;i<8;i++)note(BASS,u+i*2,1.6,c.r+12,.2,0);
      for(int i=0;i<4;i++)drum(KICK,u+i*4,.36,0);for(int i=0;i<8;i++)drum(HAT,u+i*2,.07,0);
      drum(SNARE,u+4,.2,0);drum(SNARE,u+12,.2,0);}
    // Everything drops away to a heartbeat.
    if(k==6)for(int b=0;b<2;b++)drum(KICK,t+b*16,.45,0),drum(KICK,t+b*16+3,.3,0);}
  // just / one / more / floor: four hits, half a second apart, each louder.
  for(int i=0;i<4;i++){double t=224+i*8;drum(TIMP,t,.32+.12*i,hz(40));drum(KICK,t,.3+.08*i,0);
    note(BRASS,t,5,40,.10+.03*i,-.3);note(BRASS,t,5,52,.10+.03*i,.3);if(i>1)note(BRASS,t,5,59,.08+.03*i,0);}
  for(int i=0;i<16;i++)drum(SNARE,240+i,.04+.02*i,0);
  char b[2048]="";char v[1024];strcpy(v,VERSE);
  for(char*k=strtok(v," ");k;k=strtok(0," ")){char q[16];int len=2*atoi(strchr(k,':')+1);*strchr(k,':')=0;sprintf(q,"%s:%d ",k,len);strcat(b,q);}
  tune(FLUTE,0,b,0,.2,0);
  finish("title_prologue.wav",.108);}
// The loop, 32 bars: chorus, verse, bigger chorus, then a breath that winds up again.
static void fast(void){ start(240,32);
  for(int b=0;b<32;b++){int sec=b/8;Ch c=sec%2?V[b%8]:R[b%8];double t=b*16;int calm=sec==3,last=b%8==7;
    harp(c,t,calm?.1:.11); if(b%2==0)note(BELL,t,8,c.a+24,.07,.4);
    for(int v=0;v<3;v++){note(STR,t,16,(&c.a)[v],calm?.08:.11,v-1);
      if(!calm){note(BRASS,t,5,(&c.a)[v],.08,(v-1)*.6);note(BRASS,t+6,2,(&c.a)[v],.08,(v-1)*.6);note(BRASS,t+10,4,(&c.a)[v],.07,(v-1)*.6);}}
    int g[8]={0,0,12,0,0,12,0,12};
    for(int i=0;i<8;i++)if(!calm||i%4==0)note(BASS,t+i*2,calm?6:1.7,c.r+12+(calm?0:g[i]),calm?.2:.27,0);
    if(!calm){drum(KICK,t,.5,0);drum(KICK,t+8,.46,0);drum(KICK,t+(b%2?6:10),.36,0);drum(SNARE,t+4,.38,0);drum(SNARE,t+12,.4,0);
      for(int i=0;i<8;i++)drum(i==7?OPEN:HAT,t+i*2,i%2?.07:.11,0);
      if(b%8==0){drum(CRASH,t,.36,0);drum(TIMP,t,.4,hz(c.r+12));}
      if(last){double q[4]={150,120,95,75};for(int i=0;i<4;i++)drum(TOM,t+8+i*2,.42,q[i]);}
    }else{drum(KICK,t,.4,0);if(b%8>=2)drum(SNARE,t+8,.2+.02*(b%8),0);for(int i=0;i<4;i++)drum(HAT,t+i*4,.07,0);
      if(b%8==0)drum(CRASH,t,.22,0);if(b%8>=4)drum(KICK,t+4,.3,0),drum(KICK,t+12,.3,0);
      if(b%8>=6)for(int i=0;i<16;i++)drum(SNARE,t+i,.04+.011*(i+(b%8-6)*16),0);}}
  tune(LEAD,0,CHORUS,0,.26,.05);tune(BRASS,0,CHORUS,-12,.17,-.2);
  tune(LEAD,128,VERSE,0,.26,.05);tune(BRASS,128,VERSE,0,.10,-.3);
  tune(LEAD,256,CHORUS,0,.26,.05);tune(BRASS,256,CHORUS,-12,.17,-.2);tune(BELL,256,CHORUS,12,.07,.35);
  tune(FLUTE,384,VERSE,0,.3,0);
  finish("title_loop.wav",.17);}
int main(void){prologue();fast();}
