// levels.c: one floor tune for each level of the dungeon, plus the horde's.
// (Level 1, the sunset forest, keeps "Going Down" from battle.c.)
// All original, played on the title theme's homemade synthesizer (engine.h).
//
// Every tune has 64 bars and a camp version of exactly the same length, so the game
// can fade between fight and camp without losing the beat.
//
// A tune is a recipe: chords, two melodies, and grooves drawn as text. In a groove,
// each of the 16 characters is a sixteenth note and the digit is how hard it hits.
//   ./levels check      looks for wrong lengths and sour notes
//   ./levels 2          renders level 2 (floor and camp); 8 is the horde
#include "engine.h"
#include <ctype.h>
typedef struct{
  const char*file;double bpm;
  const char*sections;   // eight bars each: g groove, W melody one, w same on other
                         // instruments, R the big tune, h hush, H hush with melody one
  const char*chA,*chR,*walk,*rise;
  const char*bass;       // 0 root, 5 fifth, 7 seventh, 8 octave
  const char*kick,*snare,*hat,*tom,*metal;
  int arpI;double arpStep;const char*arp;double arpV;   // which chord tones, in order
  int walkI,altI,riseI;double pad,stab;
}Song;
static const Song SONGS[]={
 // 2. Moonlit crypts: half-time and hollow, with music-box bells.
 {"crypts",180,"gWgRHwRh","Em Em C B Em Am F B","C D Em G Am Em F B",
  "B4:6 C5:2 B4:8 G4:6 F#4:2 E4:8 -:4 G4:4 C5:6 E5:2 D#5:12 -:4 E5:6 F#5:2 G5:8 E5:4 C5:4 A4:8 -:4 A4:4 C5:4 F5:4 D#5:8 B4:4 -:4",
  "G5:8 E5:4 C5:4 F#5:8 D5:4 A4:4 G5:6 F#5:2 E5:4 B4:4 D5:12 -:4 C5:4 E5:4 A5:6 G5:2 G5:8 E5:4 B4:4 A5:4 F5:4 C5:4 A4:4 B4:6 C5:2 D#5:4 F#5:4",
  "0..0..8...0.5...","9.....5...6.....","........8......2","4.2.4.2.4.2.4.22","............4.3.","................",
  HARP,2,"01232123",.085,BELL,FLUTE,LEAD,.07,0},
 // 3. Orc war camp: war drums and low brass, hardly any cymbals.
 {"orc",210,"gWRgWhRw","Dm Dm Eb Eb Dm Dm Cm Dm","Gm Dm Eb Bb Gm Dm Eb A",
  "D4:4 D4:2 F4:2 A4:4 G4:4 F4:6 E4:2 D4:8 Eb4:4 Eb4:2 G4:2 Bb4:4 G4:4 G4:6 F4:2 Eb4:8 D4:4 F4:4 A4:4 D5:4 C5:4 A4:4 F4:8 Eb4:4 G4:4 C5:6 Bb4:2 A4:12 -:4",
  "D5:6 C5:2 Bb4:4 G4:4 A4:4 D5:4 F5:8 Eb5:6 D5:2 Bb4:4 G4:4 F4:4 Bb4:4 D5:8 G5:6 F5:2 D5:4 Bb4:4 A4:4 D5:4 A5:8 G5:4 Bb5:4 Eb5:8 E5:4 C#5:4 A4:8",
  "0.0.0.0.0.0.8.0.","9..6..9...6.9...","....6.......7...","2...............","7.4.5.7.4.6.7.55","................",
  HARP,4,"0121",.06,BRASS,SQ,BRASS,.06,.09},
 // 4. Drowned temple: ripples in groups of three over a floating flute.
 {"sunken",190,"gWRhWgRH","Gm C Gm C Eb F D D","Eb F Gm Bb Eb F D D",
  "D5:6 C5:2 Bb4:8 C5:4 E5:4 G5:8 F5:2 G5:2 D5:4 Bb4:8 E5:6 D5:2 C5:8 Bb4:4 Eb5:4 G5:8 A5:6 G5:2 F5:4 C5:4 D5:4 F#5:4 A5:8 F#5:4 D5:4 A4:4 -:4",
  "G5:4 Bb5:8 G5:4 A5:4 C6:8 A5:4 Bb5:6 A5:2 G5:4 D5:4 F5:12 -:4 Eb5:4 G5:4 Bb5:4 Eb6:4 C6:6 Bb5:2 A5:4 F5:4 F#5:6 G5:2 A5:4 D6:4 A5:12 -:4",
  "0.....5...8.....","8.....6...6.....","....4.......5...","3..3..3..3..3.3.","..........3..3..","................",
  HARP,1,"0123210123210123",.055,FLUTE,BELL,FLUTE,.085,0},
 // 5. Black hole: a machine-steady pulse and one long, lonely synth line.
 {"abyss",220,"gWgRhRwg","Cm Cm Ab Ab Fm Fm G G","Ab Bb Cm Eb Ab Bb G G",
  "G4:12 C5:4 Eb5:12 -:4 C5:12 Eb5:4 Ab5:12 -:4 F5:8 Ab5:4 C6:4 C6:6 Bb5:2 Ab5:8 G5:8 D5:4 B4:4 D5:12 -:4",
  "C5:2 Eb5:2 Ab5:4 C6:8 D6:4 Bb5:4 F5:8 Eb5:2 G5:2 C6:4 Eb6:8 D6:2 C6:2 Bb5:4 G5:8 Ab5:4 C6:4 Eb6:4 C6:4 D6:6 C6:2 Bb5:4 F5:4 G5:4 B5:4 D6:8 B5:4 G5:4 D5:8",
  "..0...0...0...8.","9...9...9...9...","....5.......5...","..6...6...6...6.","................","................",
  SQ,1,"0213021302130123",.04,LEAD,FLUTE,LEAD,.075,0},
 // 6. Foundry city: hammers on metal, clipped riffs, everything in lockstep.
 {"citadel",200,"gWgRwhRW","Bm Bm G A Bm Bm Em F#","G A Bm D Em G F# F#",
  "B4:2 B4:2 D5:2 B4:2 F#5:4 E5:2 D5:2 B4:2 D5:2 F#5:4 B4:8 G4:2 B4:2 D5:4 G5:4 F#5:2 D5:2 C#5:4 E5:4 A4:8 B4:2 B4:2 D5:2 B4:2 F#5:4 A5:2 G5:2 F#5:6 E5:2 D5:4 B4:4 E5:2 G5:2 B5:4 G5:4 E5:4 F#5:4 C#5:4 A#4:4 -:4",
  "B5:6 A5:2 G5:4 D5:4 C#5:4 E5:4 A5:8 B5:4 F#5:4 D5:4 F#5:4 A5:12 -:4 G5:6 F#5:2 E5:4 B4:4 D5:4 G5:4 B5:8 A#5:4 C#6:4 F#5:8 E5:2 F#5:2 C#5:4 A#4:8",
  "00.00.8.00.00.75","9..5..7...9.5...","....7.......7..3","4.4.4.4.4.4.4.4.","................","..5.....6..5..4.",
  SQ,2,"02120212",.035,SQ,BRASS,LEAD,.055,.08},
 // 7. Eclipse over lava: full speed. Its big tune is the TITLE THEME's chorus,
 // darker, because whoever gets this far has nearly reached the Keeper.
 {"hellgate",240,"gWRgWhRR","Fm Fm Db Eb Fm Bbm Gb C","Db Eb Fm Ab Db Eb C C",
  "F4:4 Ab4:4 C5:8 Db5:2 C5:2 Ab4:4 F4:8 Ab4:4 Db5:4 F5:8 Eb5:6 Db5:2 Bb4:8 C5:4 F5:4 Ab5:8 Bb5:6 Ab5:2 F5:4 Db5:4 Gb5:4 Bb5:4 Db5:8 E5:4 G5:4 C5:8",
  "F5:6 Eb5:2 Db5:4 Ab4:4 G5:6 F5:2 Eb5:4 Bb4:4 Ab5:6 G5:2 F5:8 Eb5:4 C5:4 Ab4:8 F5:4 Ab5:4 Db5:8 Eb5:4 G5:4 Bb5:8 C6:4 Bb5:4 G5:4 E5:4 C5:12 -:4",
  "0.000.000.000.80","9.5.6.5.9.5.6.55","....7.......8...","5.3.5.3.5.3.5.3.","................","................",
  HARP,2,"03210321",.05,BRASS,LEAD,LEAD,.09,.09},
 // The horde: no scene-setting, just a stampede. Drums up front, short shouts.
 // It ran at 240 at first and Josh found it rushed. At 200, with gaps in the bass and
 // drums, it still pushes but leaves room for the fight.
 {"horde",200,"gWgRWgRw","Am Am Bb Bb Am Am G E","F G Am Am F G E E",
  "A4:2 C5:2 E5:4 D5:2 C5:2 A4:4 E5:4 A4:4 -:8 Bb4:2 D5:2 F5:4 D5:2 C5:2 Bb4:4 F5:4 Bb4:4 -:8 A4:2 C5:2 E5:4 A5:2 G5:2 E5:4 C5:4 E5:4 -:8 G5:4 D5:4 B4:4 D5:4 E5:4 G#4:4 B4:8",
  "A5:8 F5:4 C5:4 B5:8 G5:4 D5:4 C6:8 A5:4 E5:4 A5:12 -:4 F5:4 A5:4 C6:8 D6:6 C6:2 B5:4 G5:4 E5:4 G#5:4 B5:8 E5:12 -:4",
  "0...8.0.0...8.7.","9.....7.9...6...","....8.......8...","5...3...5...3...","......3.......4.","................",
  SQ,2,"01210121",.03,BRASS,LEAD,LEAD,.06,.1}};
enum{COUNT=sizeof SONGS/sizeof*SONGS};

// "Bbm" becomes a low root and three voices tucked in near middle C, so neighboring
// chords slide into each other instead of jumping about.
static void chords(const char*s,Ch*out){char b[128];strcpy(b,s);int n=0;
  for(char*k=strtok(b," ");k;k=strtok(0," ")){char q[8];int i=1;q[0]=k[0];if(k[1]=='#'||k[1]=='b')q[i++]=k[1];
    int minor=k[i]=='m';q[i]='0';q[i+1]=0;int r=(int)pitch(q)%12,v[3]={r,r+(minor?3:4),r+7};
    for(int j=0;j<3;j++){v[j]%=12;while(v[j]<55)v[j]+=12;}
    for(int x=0;x<2;x++)for(int y=0;y<2;y++)if(v[y]>v[y+1]){int z=v[y];v[y]=v[y+1];v[y+1]=z;}
    while(r<26)r+=12; out[n++]=(Ch){r,v[0],v[1],v[2]};}
  if(n!=8)printf("!! %d chords in %s\n",n,s);}
static int tone(Ch c,int i){int v[3]={c.a,c.b,c.c};return v[i%3]+12*(i/3);}
static double hitAt(const char*g,int i){return isdigit(g[i])?(g[i]-'0')/9.:0;}

static void arps(const Song*s,Ch c,double t,double v,int inst,double step){int n=(int)strlen(s->arp),k=(int)(16/step);
  for(int i=0;i<k;i++)note(inst,t+i*step,step,tone(c,s->arp[i%n]-'0')+12,v*(i%4?.8:1),sin(i*.9)*.5);}
static double loud(int p){return p==BELL?.13:p==FLUTE?.22:p==SQ?.13:p==BRASS?.19:.18;}

static void floorTune(const Song*s,const char*fn){ start(s->bpm,64);Ch A[8],R[8];chords(s->chA,A);chords(s->chR,R);
  for(int b=0;b<64;b++){char sec=s->sections[b/8];int big=sec=='R',hush=sec=='h'||sec=='H',last=b%8==7;
    Ch c=big?R[b%8]:A[b%8];double t=b*16;
    arps(s,c,t,s->arpV*(hush?1.2:1),s->arpI,s->arpStep);
    if(b>=8)for(int v=0;v<3;v++)note(STR,t,16,(&c.a)[v],s->pad*(big?1.2:.8),v-1);
    if(s->stab>0&&!hush&&(big||sec=='g'))for(int v=0;v<3;v++){note(BRASS,t,3,(&c.a)[v],s->stab*.7,(v-1)*.6);note(BRASS,t+6,2,(&c.a)[v],s->stab*.7,(v-1)*.6);}
    if(hush){note(BASS,t,12,c.r+12,.2,0);drum(TIMP,t,.22,hz(c.r+12));if(last)for(int i=0;i<8;i++)drum(SNARE,t+8+i,.05+.02*i,0);continue;}
    for(int i=0;i<16;i++){char q=s->bass[i];if(q!='.')note(BASS,t+i,1.6,c.r+12+(q=='8'?12:q=='7'?10:q=='5'?7:0),.24,0);
      double v; if((v=hitAt(s->kick,i))>0)drum(KICK,t+i,.46*v,0);
      if((v=hitAt(s->snare,i))>0&&!(last&&i>=8))drum(SNARE,t+i,.36*v,0);
      if((v=hitAt(s->hat,i))>0)drum(HAT,t+i,.13*v,0);
      if((v=hitAt(s->tom,i))>0)drum(TOM,t+i,.42*v,i%4==0?80:i%2?140:110);
      // The hammer: a short, clangy high bell that isn't quite in tune, like steel.
      if((v=hitAt(s->metal,i))>0)note(BELL,t+i,.5,c.r+60.4,.10*v,.4),drum(HAT,t+i,.12*v,0);}
    if(last)for(int i=0;i<4;i++)drum(TOM,t+8+i*2,.3,150-22*i);
    if(b%8==0&&(big||b==0))drum(CRASH,t,.2,0);}
  for(int k=0;k<8;k++){char sec=s->sections[k];double t=k*128;
    if(sec=='W')tune(s->walkI,t,s->walk,0,loud(s->walkI),.05);
    if(sec=='w')tune(s->altI,t,s->walk,0,loud(s->altI),-.1);
    if(sec=='H')tune(FLUTE,t,s->walk,0,.2,0);
    if(sec=='R'){tune(s->riseI,t,s->rise,0,loud(s->riseI),.05);
      if(s->riseI!=FLUTE)tune(BRASS,t,s->rise,-12,.09,-.2);
      if(k>4)tune(BELL,t,s->rise,s->riseI==FLUTE?0:12,.045,.35);}}
  finish(fn,.13);}
// Camp: the same song by the fire. No drums, a soft harp and the flute.
static void campTune(const Song*s,const char*fn){ start(s->bpm,64);Ch A[8],R[8];chords(s->chA,A);chords(s->chR,R);
  for(int b=0;b<64;b++){int big=s->sections[b/8]=='R';Ch c=big?R[b%8]:A[b%8];double t=b*16;
    arps(s,c,t,.09,HARP,s->arpStep<2?2:s->arpStep);note(BASS,t,14,c.r+12,.1,0);
    for(int v=0;v<3;v++)note(STR,t,16,(&c.a)[v],.05,v-1);
    if(b%4==0)note(BELL,t,8,c.a+24,.05,.4);}
  for(int k=0;k<8;k++){char sec=s->sections[k];
    if(sec=='W'||sec=='H')tune(FLUTE,k*128,s->walk,0,.18,0); if(sec=='R')tune(FLUTE,k*128,s->rise,0,.15,0);
    if(sec=='w')tune(BELL,k*128,s->walk,0,.1,.2);}
  finish(fn,.085);}

// I can't trust ears I don't have, so this looks for the two mistakes that hurt:
// a melody that doesn't fill its eight bars, and a held note a half step away from
// the chord underneath it.
static void check(const Song*s){for(int m=0;m<2;m++){Ch C[8];chords(m?s->chR:s->chA,C);char b[2048];strcpy(b,m?s->rise:s->walk);double at=0;
  for(char*k=strtok(b," ");k;k=strtok(0," ")){double len=atof(strchr(k,':')+1);
    if(k[0]!='-'&&len>=4){int bar=(int)(at/16);if(bar>7)break;int p=(int)pitch(k)%12,in=0,sour=0;for(int j=0;j<3;j++){int d=abs(p-(&C[bar].a)[j]%12);if(!d)in=1;if(d==1||d==11)sour=1;}
      if(sour&&!in)printf("%s %s bar %d: %s is sour\n",s->file,m?"rise":"walk",bar+1,k);}
    at+=len;}
  if(at!=128)printf("%s %s: %g sixteenths, not 128\n",s->file,m?"rise":"walk",at);}
  const char*g[]={s->bass,s->kick,s->snare,s->hat,s->tom,s->metal};for(int i=0;i<6;i++)if(strlen(g[i])!=16)printf("%s groove %d has %zu steps\n",s->file,i,strlen(g[i]));}
int main(int n,char**a){ if(n<2||!strcmp(a[1],"check")){for(int i=0;i<COUNT;i++)check(&SONGS[i]);puts("checked");return 0;}
  // The files are named after the game's level ids (DungeonGame.zones).
  const Song*s=&SONGS[atoi(a[1])-2];char f[64];
  if(!strcmp(s->file,"horde")){floorTune(s,"music_horde.wav");return 0;}
  sprintf(f,"music_floor_%s.wav",s->file);floorTune(s,f);
  sprintf(f,"music_camp_%s.wav",s->file);campTune(s,f);return 0;}
