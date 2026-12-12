// Measured source rectangles include padding. All sprites face up.
export const FLEET_IMAGE="./assets/fleet-reference.png";
export const FLEET_SIZE=[1261,1247];
export const FLEET_ART={
  "kamaz-crane": {
    "rect": [
      127,
      41,
      106,
      260
    ],
    "length": 94
  },
  "gazelle-next-van": {
    "rect": [
      420,
      73,
      120,
      224
    ],
    "length": 54
  },
  "gaz53-scissor-lift": {
    "rect": [
      724,
      66,
      111,
      229
    ],
    "length": 65
  },
  "gaz53-aerial-lift": {
    "rect": [
      1034,
      67,
      110,
      234
    ],
    "length": 70
  },
  "gaz3307-tipper": {
    "rect": [
      117,
      365,
      126,
      239
    ],
    "length": 65
  },
  "gazon-next-flatbed": {
    "rect": [
      418,
      359,
      126,
      244
    ],
    "length": 66
  },
  "kamaz6520-tipper": {
    "rect": [
      716,
      359,
      126,
      246
    ],
    "length": 79
  },
  "maz-tipper": {
    "rect": [
      1027,
      357,
      123,
      251
    ],
    "length": 80
  },
  "gazelle-business-flatbed": {
    "rect": [
      120,
      674,
      121,
      234
    ],
    "length": 56
  },
  "uaz39094-utility": {
    "rect": [
      417,
      662,
      125,
      234
    ],
    "length": 46
  },
  "maz-crane": {
    "rect": [
      717,
      643,
      128,
      270
    ],
    "length": 92
  },
  "gazelle-next-aerial-lift": {
    "rect": [
      1027,
      657,
      126,
      254
    ],
    "length": 64
  },
  "uaz2206-minibus": {
    "rect": [
      107,
      1003,
      143,
      182
    ],
    "length": 44
  },
  "gaz53-ks1571-crane": {
    "rect": [
      420,
      937,
      117,
      252
    ],
    "length": 75
  }
};

 // Original pre-Blender atlas: rows are model IDs, columns face SE, SW, NW, NE.
export const CLASSIC_FLEET_IMAGE='./assets/fleet-atlas.webp';
export const CLASSIC_FLEET_SIZE=[1536,1024];
// Measured alpha bounds of all 12 original poses. The painted cells are not
// evenly spaced: a uniform 4x3 grid crops bumpers and leaks nearby sprites.
const classicRects={
 van:[[40,45,351,302],[420,41,336,303],[772,46,330,288],[1173,57,343,285]],
 express:[[48,370,322,300],[437,369,316,298],[789,394,307,262],[1185,386,322,275]],
 truck:[[23,671,365,303],[416,670,350,304],[781,683,342,284],[1163,694,350,281]]
};
export function classicVehicleArt(id,angle=Math.PI/4){
 const sprite=FLEET_ART[id];
 if(sprite)return {src:FLEET_IMAGE,size:FLEET_SIZE,rect:sprite.rect,kind:'topdown',rotation:angle+Math.PI/2};
 if(!Object.hasOwn(classicRects,id))return null;
 const turn=Math.round((angle-Math.PI/4)/(Math.PI/2)),col=(turn%4+4)%4;
 return {src:CLASSIC_FLEET_IMAGE,size:CLASSIC_FLEET_SIZE,rect:classicRects[id][col],kind:'oblique',rotation:angle-(Math.PI/4+turn*Math.PI/2)};
}
