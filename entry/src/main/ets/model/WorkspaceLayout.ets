/** Available-space layout, independent of phone/tablet names and orientation flags. */
export class WorkspaceLayout {
  margin:number=16; wide:boolean=false; floating:boolean=false;
  expandedBoardY:number=16;
  boardX:number=16;boardY:number=16;boardW:number=320;boardH:number=320;
  panelX:number=16;panelY:number=352;panelW:number=320;panelH:number=300;
  previewW:number=320;previewH:number=200;layersH:number=64;inspectorW:number=320;
}
export function workspaceLayout(width:number,height:number,top:number,bottom:number,aspect:number):WorkspaceLayout {
  const out=new WorkspaceLayout();out.margin=width<360?12:width>=720?24:16;
  const m=out.margin,usableW=Math.max(160,width-2*m),usableH=Math.max(180,height-top-bottom-2*m),ratio=Math.max(.3,Math.min(3,aspect));
  // Side-by-side needs horizontal space AND a wide window. Portrait tablets stay stacked.
  out.wide=width>=640&&height-top-bottom-2*m>=160&&usableW>=usableH*1.1;
  // Compact landscape uses the canvas sidebar even if the full editor still
  // needs its stacked inspector at this width.
  const homeWide=out.wide||(width>=480&&width>height&&usableW>=usableH*1.15);
  out.floating=!homeWide&&usableH<360;
  out.panelW=homeWide?Math.min(420,Math.max(width<640?220:300,width*.34)):usableW;
  const stageW=homeWide?Math.max(120,width-out.panelW-3*m):usableW;
  const reserve=out.floating?88:homeWide?0:Math.min(320,Math.max(Math.min(width,height)<600?180:248,usableH*.28));
  out.boardW=Math.min(stageW,Math.max(96,usableH-reserve-12)*ratio);out.boardH=out.boardW/ratio;
  out.boardX=m+(stageW-out.boardW)/2;out.boardY=top+m;out.expandedBoardY=out.boardY;
  if(out.floating){out.boardW=Math.min(usableW,Math.max(96,usableH-88)*ratio);out.boardH=out.boardW/ratio;out.boardX=m+(usableW-out.boardW)/2;out.boardY=top+m+Math.max(0,(usableH-88-out.boardH)/2);}
  out.panelX=homeWide?width-m-out.panelW:m;out.panelY=homeWide?out.boardY:out.boardY+out.boardH+12;
  const panelRoom=height-bottom-m-out.panelY;
  out.panelH=Math.max(128,homeWide?panelRoom:Math.min(320,panelRoom));
  if(out.floating){out.panelW=Math.min(360,width-32);out.panelX=(width-out.panelW)/2;out.panelY=height-bottom-68;out.panelH=52;}
  const body=Math.max(120,height-top-bottom-76);
  out.previewW=out.wide?width-Math.min(400,Math.max(300,width*.4)):width;
  out.layersH=100;
  const stackedPreview=width>=600?Math.min(520,body*.52,width*.72):Math.min(430,body*.56);
  out.previewH=out.wide?Math.max(64,body-124):Math.max(100,Math.min(stackedPreview,body-100-60-120));
  out.inspectorW=out.wide?width-out.previewW:width;return out;
}

export function canvasToolsLayout(width:number,height:number,top:number,bottom:number,aspect:number,toolsHeight:number):WorkspaceLayout {
  const out=workspaceLayout(width,height,top,bottom,aspect);if(!out.floating)return out;
  const available=Math.max(36,height-bottom-68-8-toolsHeight-16-top),ratio=Math.max(.3,Math.min(3,aspect));
  out.boardH=Math.min(out.boardH,available);out.boardW=out.boardH*ratio;
  out.boardX=(width-out.boardW)/2;out.boardY=top+(available-out.boardH)/2;
  return out;
}
