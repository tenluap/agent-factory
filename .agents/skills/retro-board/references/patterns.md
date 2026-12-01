# Code patterns

Copy-paste `execute` snippets for the retro skeleton. Each block is one call; ids assigned without `const` persist as globals into later calls. Screenshot after each block.

```js
// 0 · tokens
SetVariables({
  ground:{type:"color",value:"#EFE4CC"},
  paper:{type:"color",value:"#FCF6E7"},
  ink:{type:"color",value:"#14252C"},
  "ink-soft":{type:"color",value:"#4B5A52"},
  "ink-faint":{type:"color",value:"#8C8A7A"},
  hot:{type:"color",value:"#C8462F"},
  gold:{type:"color",value:"#C9A227"},
  "font-display":{type:"string",value:"Anton"},
  "font-label":{type:"string",value:"Special Elite"},
  "font-body":{type:"string",value:"Archivo"}
})
```

## 1 · frame + file strip + banner

```js
const pos=FindEmptySpace({width:1900,height:1400,padding:120})
boardId=Insert(document,{type:"frame",name:"Retro Board",x:pos.x,y:pos.y,width:1900,layout:"vertical",gap:0,fill:"$ground",clip:true,placeholder:true})

stripId=Insert(boardId,{type:"frame",name:"File Strip",layout:"horizontal",justifyContent:"space_between",alignItems:"center",padding:[0,24],height:30,width:"fill_container",fill:"#0B161B"})
Insert(stripId,{type:"text",name:"Strip Left",content:"FILE 047 / EYES ONLY / DO NOT DUPLICATE",fontFamily:"$font-label",fontSize:9,letterSpacing:2,fill:"#8FA6A0"})
Insert(stripId,{type:"text",name:"Strip Right",content:"NIGHTWATCH BUREAU · DEBRIEF 47 · PAGE 1",fontFamily:"$font-label",fontSize:9,letterSpacing:2,fill:"#8FA6A0"})

bannerId=Insert(boardId,{type:"frame",name:"Banner",layout:"horizontal",justifyContent:"space_between",alignItems:"center",padding:[0,28],height:176,width:"fill_container",fill:"$ink",stroke:"$gold",strokeWidth:{bottom:3}})
stampCol=Insert(bannerId,{type:"frame",name:"Stamp Column",layout:"vertical",gap:8,alignItems:"start",width:250})
stampId=Insert(stampCol,{type:"frame",name:"Stamp",layout:"horizontal",gap:6,alignItems:"center",padding:[7,12],cornerRadius:2,stroke:"#D8503A",strokeWidth:3,rotation:-7})
Insert(stampId,{type:"text",name:"Stamp Text",content:"TOP SECRET",fontFamily:"$font-label",fontSize:19,letterSpacing:2.5,fill:"#F0745C"})
Insert(stampCol,{type:"text",name:"Stamp Sub",content:"authorised for this room only",fontFamily:"$font-label",fontSize:9,letterSpacing:1,fill:"#7E958F"})

titleCol=Insert(bannerId,{type:"frame",name:"Title Block",layout:"vertical",gap:7,alignItems:"center"})
Insert(titleCol,{type:"text",name:"Title",content:"THE SPRINT DEBRIEF",fontFamily:"$font-display",fontSize:74,letterSpacing:1.5,lineHeight:1,fill:"#F4EBD7"})
Insert(titleCol,{type:"text",name:"Subtitle",content:"sprint 47 · counter-intelligence · one very flattering email",fontFamily:"$font-label",fontSize:14,fill:"#E2B457"})

caseCol=Insert(bannerId,{type:"frame",name:"Case Column",layout:"vertical",gap:6,alignItems:"end",width:250})
Insert(caseCol,{type:"text",name:"Case Label",content:"CASE NO.",fontFamily:"$font-label",fontSize:9,letterSpacing:2,fill:"#7E958F"})
Insert(caseCol,{type:"text",name:"Case Number",content:"047-A",fontFamily:"$font-display",fontSize:34,lineHeight:1,fill:"#F4EBD7"})
Insert(caseCol,{type:"text",name:"Case Date",content:"26 JUL 2025 · 09 ATTENDEES",fontFamily:"$font-label",fontSize:9,letterSpacing:1.2,fill:"#8FA6A0"})

bodyId=Insert(boardId,{type:"frame",name:"Body",layout:"vertical",gap:16,padding:[22,28],width:"fill_container"})
```

## 2 · warm-up strip

```js
iceId=Insert(bodyId,{type:"frame",name:"Warm-up",layout:"vertical",gap:10,padding:[14,18,15],width:"fill_container",fill:"#F8F0DC",stroke:"$ink",strokeWidth:2,cornerRadius:4})
headId=Insert(iceId,{type:"frame",name:"Warm-up Head",layout:"horizontal",justifyContent:"space_between",alignItems:"center",width:"fill_container"})
Insert(headId,{type:"text",name:"Section",content:"00 · WARM-UP · FIRST FIVE MINUTES",fontFamily:"$font-label",fontSize:8.5,letterSpacing:2,fill:"$ink-faint"})
Insert(headId,{type:"text",name:"Timer",content:"5 MIN · THEN WE START",fontFamily:"$font-label",fontSize:9,letterSpacing:1.4,fill:"$ink-faint"})
bodyRow=Insert(iceId,{type:"frame",name:"Warm-up Body",layout:"horizontal",gap:24,alignItems:"end",width:"fill_container"})
copyCol=Insert(bodyRow,{type:"frame",name:"Warm-up Copy",layout:"vertical",gap:4,width:604})
Insert(copyCol,{type:"text",name:"Warm-up Title",content:"SAFE HOUSE CHECK-IN",fontFamily:"$font-display",fontSize:34,lineHeight:1.05,textGrowth:"fixed-width",width:"fill_container",fill:"$ink"})
Insert(copyCol,{type:"text",name:"Warm-up Sub",content:"Say the codename you draw, then the small win you are smuggling into this retro. One sentence each, clockwise.",fontFamily:"$font-label",fontSize:11,lineHeight:1.45,textGrowth:"fixed-width",width:"fill_container",fill:"$ink-soft"})
tagsId=Insert(bodyRow,{type:"frame",name:"Tags",layout:"horizontal",gap:8,alignItems:"end",width:"fill_container"})
for (const [i,n] of ["GREY HERON","PAPER LANTERN","COLD KETTLE","NIGHT BUS","QUIET RADIO",""].entries()) {
  const tagId=Insert(tagsId,{type:"frame",name:"Tag "+(i+1),layout:"vertical",gap:1,padding:[6,8,7],width:186,fill:n?"#FFFDF5":"#F2E0B6",stroke:n?"$ink":"$hot",strokeWidth:1.5,cornerRadius:2,rotation:i%2?-1.5:1.2})
  Insert(tagId,{type:"text",name:"Tag Code",content:"C-0"+(i+1),fontFamily:"$font-label",fontSize:7.5,letterSpacing:1.2,fill:n?"#C08A1E":"$hot"})
  Insert(tagId,{type:"text",name:"Tag Name",content:n||"YOUR OWN",fontFamily:"$font-display",fontSize:15,lineHeight:1.2,fill:n?"$ink":"#8B7A55"})
}
```

Fixed `width: 186` on tags is deliberate: `fill_container` in a row rounds down and the last card clips by 2–4px.

## 3 · six panels with notes and slot cards

```js
const P={kraft:"#F2E0B6",white:"#FFFDF5"}
const panels=[
 {n:"01",hue:"#2E7D6E",pale:"#E7F1EC",icon:"eye",title:"CLEAN COVER",sub:"What went well?",slot:"EVIDENCE",
  notes:[["Badge pulled in 41 minutes.",0,0,158,58,-1.4,"kraft"],["Ghost employer caught at screening.",166,4,132,52,1.2,"white"],["Legal killed the countersign clause.",8,74,150,56,1,"white"],["Zero screenshots left the building.",170,70,120,52,-1.2,"kraft"],["Weekly reconciliation caught it.",300,16,158,54,1.2,"white"]]}
 // … five more, one per question
]
const gridId=Insert(bodyId,{type:"frame",name:"Panels",layout:"vertical",gap:16,width:"fill_container"})
panelIds=[]
for (let r=0;r<2;r++){
  const rowId=Insert(gridId,{type:"frame",name:"Panel Row"+(r+1),layout:"horizontal",gap:16,width:"fill_container",alignItems:"start"})
  for (const p of panels.slice(r*3,r*3+3)) {
    const pid=Insert(rowId,{type:"frame",name:"Panel "+p.n,layout:"vertical",gap:8,padding:[15,18,15],width:"fill_container",fill:p.pale,stroke:p.hue,strokeWidth:2,cornerRadius:4,clip:true})
    panelIds.push(pid)
    const head=Insert(pid,{type:"frame",name:"Panel Head",layout:"horizontal",justifyContent:"space_between",alignItems:"start",width:"fill_container"})
    const left=Insert(head,{type:"frame",name:"Head Left",layout:"vertical",gap:3,width:"fill_container"})
    const chipRow=Insert(left,{type:"frame",name:"Chip Row",layout:"horizontal",gap:7,alignItems:"center"})
    const chip=Insert(chipRow,{type:"frame",name:"Chip",padding:[2,6],cornerRadius:2,fill:p.hue})
    Insert(chip,{type:"text",name:"Chip Num",content:p.n,fontFamily:"$font-label",fontSize:10,letterSpacing:1.6,fill:"#FCF6E7"})
    Insert(chipRow,{type:"text",name:"Section",content:"EVIDENCE",fontFamily:"$font-label",fontSize:8.5,letterSpacing:2,fill:"$ink-faint"})
    Insert(left,{type:"text",name:"Panel Title",content:p.title,fontFamily:"$font-display",fontSize:33,lineHeight:1.05,textGrowth:"fixed-width",width:"fill_container",fill:"$ink"})
    Insert(left,{type:"text",name:"Panel Sub",content:p.sub,fontFamily:"$font-label",fontSize:12.5,fill:p.hue})
    const ring=Insert(head,{type:"frame",name:"Icon Ring",width:64,height:64,cornerRadius:99,fill:"$ground",stroke:p.hue,strokeWidth:1.5,justifyContent:"center",alignItems:"center"})
    Insert(ring,{type:"icon",name:"Panel Icon",library:"lucide",icon:p.icon,width:30,height:30,fill:p.hue})

    const field=Insert(pid,{type:"frame",name:"Note Area",layout:"none",width:"fill_container",height:200})
    for (const [text,x,y,w,h,rot,c] of p.notes) {
      const noteId=Insert(field,{type:"frame",name:"Note",x:x+3,y:y+3,width:w,height:h,rotation:rot,fill:P[c],cornerRadius:1,padding:[6,7],layout:"vertical",effect:{type:"shadow",shadowType:"outer",offset:{x:0,y:1},blur:3,color:"#14252426"}})
      Insert(noteId,{type:"text",name:"Note Text",content:text,fontFamily:"$font-label",fontSize:9.5,lineHeight:1.35,textGrowth:"fixed-width",width:"fill_container",fill:"$ink"})
    }
    const slot=Insert(field,{type:"frame",name:"Slot",x:470,y:88,width:82,layout:"vertical",gap:5,alignItems:"end"})
    Insert(slot,{type:"text",name:"Slot Label",content:p.slot,fontFamily:"$font-label",fontSize:8.5,letterSpacing:1.2,fill:"$ink"})
    const stack=Insert(slot,{type:"frame",name:"Slot Stack",layout:"none",width:82,height:94})
    Insert(stack,{type:"rectangle",name:"Back Sheet",x:4,y:5,width:74,height:84,fill:"#D8C79E",stroke:"$ink",strokeWidth:1})
    const card=Insert(stack,{type:"frame",name:"Front Sheet",x:0,y:0,width:74,height:84,fill:"#FFFDF5",stroke:"$ink",strokeWidth:1.5,layout:"vertical",justifyContent:"end",padding:[5,6]})
    Insert(card,{type:"text",name:"Serial",content:p.n+"-A",fontFamily:"$font-label",fontSize:8,fill:"#A79C82"})
  }
}
```

Note the `+3` inset on every note: rotation grows a node's bounds, and a clipped panel will report (and visually shave) a 1–2px edge otherwise.

## 4 · evidence tape

```js
tapeId=Insert(boardId,{type:"frame",name:"Evidence Tape",layout:"none",width:"fill_container",height:14,clip:true,fill:"#F4EBD7"})
for (let i=0;i<64;i++) Insert(tapeId,{type:"rectangle",name:"Stripe",x:i*30,y:-10,width:12,height:34,rotation:45,fill:"#C8462F"})
```

The block reports "partially clipped" stripes — that is the intended effect; exclude them from the clip check.

## 5 · meme wall

```js
wallId=Insert(boardId,{type:"frame",name:"Meme Wall",layout:"vertical",gap:12,padding:[15,18,16],width:"fill_container",fill:"$paper",stroke:"$ink",strokeWidth:2,cornerRadius:4,clip:true})
head=Insert(wallId,{type:"frame",name:"Meme Head",layout:"horizontal",justifyContent:"space_between",alignItems:"end",width:"fill_container"})
Insert(head,{type:"text",name:"Meme Title",content:"SURVEILLANCE ROOM",fontFamily:"$font-display",fontSize:44,fill:"$ink"})
Insert(head,{type:"text",name:"Meme Note",content:"6 EXHIBITS · RATED BY REACTION",fontFamily:"$font-label",fontSize:9,letterSpacing:1.4,fill:"$ink-faint"})
row=Insert(wallId,{type:"frame",name:"Exhibits",layout:"horizontal",gap:12,width:"fill_container"})
const memes=[["EXHIBIT A","cat looking suspicious","Our referral form, watching me skip the outside-work question."],
             ["EXHIBIT B","burning documents","The shared drive permissions, finally dealt with."]]
for (const [code,q,caption] of memes) {
  const card=Insert(row,{type:"frame",name:"Meme "+code,layout:"vertical",gap:0,width:"fill_container",fill:"#FFFDF5",stroke:"$ink",strokeWidth:1.5,clip:true})
  const img=Insert(card,{type:"frame",name:"Meme Photo",width:"fill_container",height:186,fill:"#D8C79E"})
  Generate("stock",img,q)   // async: screenshot on a later call
  const cap=Insert(card,{type:"frame",name:"Meme Caption",layout:"vertical",gap:3,padding:[7,8,8],width:"fill_container",stroke:"$ink",strokeWidth:{top:1.5}})
  Insert(cap,{type:"text",name:"Exhibit Code",content:code,fontFamily:"$font-label",fontSize:8,letterSpacing:1.4,fill:"#C08A1E"})
  Insert(cap,{type:"text",name:"Caption",content:caption,fontFamily:"$font-label",fontSize:9.5,lineHeight:1.35,textGrowth:"fixed-width",width:"fill_container",fill:"$ink"})
}
```

## 6 · signature block

```js
sigId=Insert(document,{type:"frame",name:"Team Nova — Signature",layout:"vertical",gap:14,padding:[20,24,18],width:900,fill:"#F8F0DC",stroke:"$ink",strokeWidth:2,cornerRadius:4})
row=Insert(sigId,{type:"frame",name:"Signature Row",layout:"horizontal",gap:28,alignItems:"center",width:"fill_container"})
sig=Insert(row,{type:"frame",name:"Signature",layout:"vertical",gap:6,width:"fill_container"})
Insert(sig,{type:"text",name:"Signature Script",content:"Team Nova",fontFamily:"Alex Brush",fontSize:74,lineHeight:1.1,fill:"$ink"})
Insert(sig,{type:"rectangle",name:"Signature Rule",width:236,height:2,fill:"$hot"})
Insert(sig,{type:"text",name:"Signature Meta",content:"TEAM NOVA · FIELD UNIT · DEBRIEF 47",fontFamily:"$font-label",fontSize:9,letterSpacing:1.2,fill:"$ink-soft"})
sealBox=Insert(row,{type:"frame",name:"Seal Box",layout:"vertical",gap:7,alignItems:"center",width:196,fill:"#FCF6E7",stroke:"$ink",strokeWidth:1.5,cornerRadius:3,padding:[10,10,9]})
seal=Insert(sealBox,{type:"frame",name:"Seal",width:96,height:96,cornerRadius:99,stroke:"$ink",strokeWidth:2.5,justifyContent:"center",alignItems:"center",fill:"$ground"})
inner=Insert(seal,{type:"frame",name:"Seal Inner",width:80,height:80,cornerRadius:99,stroke:"$gold",strokeWidth:1,layout:"vertical",gap:1,justifyContent:"center",alignItems:"center"})
Insert(inner,{type:"text",name:"Seal Monogram",content:"TN",fontFamily:"$font-display",fontSize:32,lineHeight:1.1,fill:"$ink"})
Insert(inner,{type:"text",name:"Seal Micro",content:"NOVA",fontFamily:"$font-label",fontSize:7,letterSpacing:2.4,fill:"$hot"})
stampBox=Insert(row,{type:"frame",name:"Stamp Box",layout:"vertical",gap:8,alignItems:"center",width:176,fill:"#FCF6E7",stroke:"$ink",strokeWidth:1.5,cornerRadius:3,padding:[10,10,14]})
rubber=Insert(stampBox,{type:"frame",name:"Rubber Stamp",layout:"vertical",gap:3,alignItems:"center",padding:[8,12],cornerRadius:2,stroke:"$hot",strokeWidth:2.5,rotation:-6})
Insert(rubber,{type:"text",name:"Stamp Name",content:"TEAM NOVA",fontFamily:"$font-display",fontSize:21,lineHeight:1.1,fill:"$hot"})
Insert(rubber,{type:"text",name:"Stamp Micro",content:"DEBRIEFED",fontFamily:"$font-label",fontSize:8,letterSpacing:2.6,fill:"$hot"})
```

The seal inner frame needs `layout:"vertical"` — monogram above micro-label. Frames default to horizontal and the two will sit side by side.

## 7 · checks

```js
let bad=0
Get(boardId,(n,c)=>{if(c.problems&&!/Stripe|Stamp/.test(n.name)){bad++;Print("CLIP",n.name,c.problems)}})
Get(boardId,(n,c)=>{if(n.name==="Note Text"&&c.parentCtx){const b=c.bounds,p=c.parentCtx.bounds;if(b.height>p.height-10)Print("TIGHT",n.content)}})
Print("clips",bad)
TakeScreenshot([boardId])
```

After the whole board is done: clear `placeholder`, then screenshot the full frame once and one panel close-up. Compare the two — composition is judged wide, typography is judged close.
