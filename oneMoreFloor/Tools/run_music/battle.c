// battle.c: composes the music that plays DURING a run, with the same homemade
// synthesizer as the title theme (engine.h), so the
// title, the floors, the camp and the boss all sound like one game.
// Everything here is original: no license, nobody to credit.
//
// The trick for a game people play for hours: the melody only shows up for part
// of each lap. The rest is groove, so the ear gets a rest and the sword hits show.
#include "engine.h"

// ---- Going Down: floors and camp, 200 BPM, 64 bars, about 77 seconds ----
// Floors and camp are the SAME song at the same length. The game can fade from one
// to the other at any moment and they'll always be on the same beat.
static const Ch GA[8]={{33,57,60,64},{33,57,60,64},{29,57,60,65},{31,55,59,62},{33,57,60,64},{33,57,60,64},{29,57,60,65},{28,56,59,64}},
                GC[8]={{38,57,62,65},{31,55,59,62},{36,55,60,64},{33,57,60,64},{38,57,62,65},{29,57,60,65},{28,56,59,64},{28,56,59,64}};
#define WALK "-:4 E4:2 A4:2 C5:4 B4:4 A4:12 -:4 -:4 F4:2 A4:2 C5:4 D5:4 B4:12 -:4 -:4 A4:2 C5:2 E5:4 D5:4 C5:8 A4:4 -:4 A4:4 C5:4 F5:6 E5:2 E5:4 D5:4 B4:4 G#4:4"
#define RISE "F5:6 E5:2 D5:4 A4:4 B4:4 D5:4 G5:6 F5:2 E5:8 G5:4 E5:4 C5:8 -:4 A4:4 D5:4 F5:4 A5:6 G5:2 F5:8 C5:4 F5:4 E5:6 F5:2 E5:4 D5:4 B4:12 -:4"
// Eight sections of eight bars. RISE uses its own chords (GC); the rest share GA.
static int isRise(int sec){return sec==3||sec==6;}
static void arp(Ch c,double t,double v){int h[8]={c.a,c.c,c.b,c.a+12,c.c,c.b,c.a+12,c.b};
  for(int i=0;i<8;i++)note(HARP,t+i*2,2,h[i]+12,v*(i%4?.8:1),sin(i*.9)*.5);}
static void floors(void){ start(200,64);
  for(int b=0;b<64;b++){int sec=b/8;Ch c=isRise(sec)?GC[b%8]:GA[b%8];double t=b*16;
    int hush=sec==4,full=isRise(sec),last=b%8==7;      // hush = the drums take a breath
    arp(c,t,hush?.09:.075);
    if(sec>=2)for(int v=0;v<3;v++)note(STR,t,16,(&c.a)[v],full?.085:.055,v-1);
    // The bass is the engine of the track: a gallop that jumps up an octave.
    int on[7]={0,3,4,6,8,11,14},up[7]={0,0,12,0,0,12,7};
    if(!hush)for(int i=0;i<7;i++)note(BASS,t+on[i],1.8,c.r+12+up[i],.25,0);
    else note(BASS,t,12,c.r+12,.2,0);
    if(full||sec==7){note(BRASS,t,3,c.b,.06,-.4);note(BRASS,t+6,3,c.c,.06,.4);}
    if(!hush){drum(KICK,t,.44,0);drum(KICK,t+6,.28,0);drum(KICK,t+8,.4,0);if(b%2)drum(KICK,t+14,.26,0);
      drum(SNARE,t+4,.27,0);drum(SNARE,t+12,.29,0);
      for(int i=0;i<8;i++)drum(HAT,t+i*2,i%2?.045:.075,0);
      if(last){double q[4]={150,120,95,75};for(int i=0;i<4;i++)drum(TOM,t+8+i*2,.28,q[i]);}
    }else{drum(KICK,t,.3,0);if(b%8>3)for(int i=0;i<4;i++)drum(HAT,t+i*4,.05,0);
      if(last)for(int i=0;i<8;i++)drum(SNARE,t+8+i,.05+.02*i,0);}
    if(b%8==0&&(full||sec==5))drum(CRASH,t,.2,0);}
  tune(SQ,128,WALK,0,.10,.15);tune(FLUTE,128,WALK,0,.12,-.1);
  tune(LEAD,384,RISE,0,.17,.05);tune(BRASS,384,RISE,-12,.09,-.2);
  tune(BELL,512,WALK,12,.09,.3);
  tune(BRASS,640,WALK,0,.15,-.1);
  tune(LEAD,768,RISE,0,.18,.05);tune(BRASS,768,RISE,-12,.11,-.2);tune(BELL,768,RISE,12,.04,.35);
  finish("music_floor_entrance.wav",.13);}
static void camp(void){ start(200,64);
  for(int b=0;b<64;b++){int sec=b/8;Ch c=isRise(sec)?GC[b%8]:GA[b%8];double t=b*16;
    arp(c,t,.10); note(BASS,t,14,c.r+12,.10,0);
    for(int v=0;v<3;v++)note(STR,t,16,(&c.a)[v],.05,v-1);
    if(b%4==0)note(BELL,t,8,c.a+24,.06,.4);}
  tune(FLUTE,128,WALK,0,.2,0);tune(FLUTE,384,RISE,-12,.2,0);
  tune(BELL,512,WALK,12,.08,.3);tune(FLUTE,768,RISE,0,.17,0);
  finish("music_camp_entrance.wav",.085);}

// ---- The Thing at the Bottom: bosses, 240 BPM, 64 bars, 64 seconds ----
static const Ch BB[8]={{26,57,62,65},{26,57,62,65},{34,58,62,65},{33,57,61,64},{26,57,62,65},{31,55,58,62},{27,55,58,63},{33,57,61,64}};
#define FANG "D5:6 E5:2 F5:4 A5:4 A5:6 G5:2 F5:4 D5:4 F5:6 G5:2 Bb5:8 A5:6 G5:2 E5:4 C#5:4 D5:4 F5:4 A5:4 D6:4 D6:6 C6:2 Bb5:4 G5:4 G5:6 Bb5:2 Eb5:4 G5:4 A5:4 G5:4 E5:4 C#5:4"
static void boss(void){ start(240,64);
  for(int b=0;b<64;b++){int sec=b/8;Ch c=BB[b%8];double t=b*16;int stalk=sec==3||sec==7,last=b%8==7,sing=sec==1||sec==2||sec==5||sec==6;
    int g[8]={0,0,12,0,0,10,12,0};
    if(!stalk)for(int i=0;i<8;i++)note(BASS,t+i*2,1.6,c.r+12+g[i],.27,0);
    else{note(BASS,t,3,c.r+12,.26,0);note(BASS,t+6,2,c.r+12,.22,0);}
    for(int v=0;v<3;v++){note(STR,t,16,(&c.a)[v],stalk?.06+.008*(b%8):.08,v-1);
      if(!stalk){note(BRASS,t,2,(&c.a)[v],.09,(v-1)*.6);note(BRASS,t+6,2,(&c.a)[v],.08,(v-1)*.6);if(!sing)note(BRASS,t+12,3,(&c.a)[v]+(b%2?12:0),.07,(v-1)*.6);}}
    if(!sing)for(int i=0;i<16;i+=2){int h[4]={c.a,c.b,c.c,c.b};note(SQ,t+i,1.5,h[(i/2)%4]+12,.045,i%4?.5:-.5);}
    if(!stalk){drum(KICK,t,.5,0);drum(KICK,t+3,.3,0);drum(KICK,t+8,.46,0);drum(KICK,t+10,.36,0);
      drum(SNARE,t+4,.34,0);drum(SNARE,t+12,.36,0);for(int i=0;i<8;i++)drum(i==7?OPEN:HAT,t+i*2,i%2?.06:.1,0);
      if(last)for(int i=0;i<4;i++)drum(TOM,t+8+i*2,.38,140-22*i);
    }else{drum(TIMP,t,.36,hz(38));drum(TIMP,t+6,.25,hz(38));if(b%2)drum(TIMP,t+12,.3,hz(33));
      if(b%8>=6)for(int i=0;i<16;i++)drum(SNARE,t+i,.04+.01*(i+(b%8-6)*16),0);}
    if(b%8==0&&!stalk)drum(CRASH,t,.3,0);}
  tune(LEAD,128,FANG,0,.2,.05);tune(BRASS,128,FANG,-12,.13,-.2);
  tune(LEAD,256,FANG,0,.2,.05);tune(BRASS,256,FANG,0,.12,-.3);tune(BELL,256,FANG,12,.05,.35);
  tune(BRASS,640,FANG,-12,.24,-.1);
  tune(LEAD,768,FANG,0,.21,.05);tune(BRASS,768,FANG,-12,.15,-.2);tune(BELL,768,FANG,12,.05,.35);
  finish("music_boss.wav",.15);}
int main(void){floors();camp();boss();}
