// theme.c: composes the title screen's music, "The Lone Knight", from nothing but
// math. It's an original tune, so there is no license to keep and nobody to credit.
//
// The instruments, drums and echo live in engine.h.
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
#include "engine.h"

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
