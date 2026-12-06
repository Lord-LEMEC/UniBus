/* UniBus — animation de la page de connexion
   Nuit étoilée + route en virages. Le car UniBus (vrai modèle 3D, rendu sous 48 angles dans car-sprite.webp)
   roule sur la route en portant le formulaire en miniature ; arrivé au repère lumineux, le formulaire
   s'envole et s'agrandit à sa place, puis le car repart et disparaît derrière lui.
   Rejoue à chaque retour sur l'écran de connexion (après déconnexion). Aucune dépendance. */
(function(){
'use strict';
var screen=document.getElementById('authScreen'), scene=document.getElementById('authScene'),
    bus=document.getElementById('authBus'), pin=document.getElementById('authPin'), wrap=document.getElementById('authWrap'),
    hero=screen&&screen.querySelector('.auth-hero');
if(!screen||!scene||!bus||!pin||!wrap) return;
var NS='http://www.w3.org/2000/svg';
var RM=!!(window.matchMedia&&matchMedia('(prefers-reduced-motion: reduce)').matches);
var SPRITE={ url:'./car-sprite.webp', cell:200, ch:137, cols:8, n:48, step:7.5 };
var ELEV=Math.sin(35*Math.PI/180);           /* hauteur de caméra utilisée pour le rendu du car */
var path=null, L=0, sStart=0, sStop=0, sEnd=0, bw=120, bh=82, W=0, H=0, mobile=false;
var anim=null, raf=0;

function clamp(v,a,b){ return v<a?a:v>b?b:v; }
function ease(t){ return t<.5?4*t*t*t:1-Math.pow(-2*t+2,3)/2; }
function easeOut(t){ return 1-Math.pow(1-t,3); }
function el(tag,attrs,parent){ var e=document.createElementNS(NS,tag); for(var k in attrs) e.setAttribute(k,attrs[k]); if(parent) parent.appendChild(e); return e; }
function rnd(seed){ return function(){ seed=(seed*16807)%2147483647; return (seed-1)/2147483646; }; }

/* longueur sur la route où x atteint une valeur donnée */
function sAtX(x){ var lo=0, hi=L; for(var i=0;i<40;i++){ var m=(lo+hi)/2; if(path.getPointAtLength(m).x<x) lo=m; else hi=m; } return lo; }

function build(){
  W=screen.clientWidth; H=Math.max(screen.clientHeight, screen.scrollHeight);
  mobile=W<=900;
  scene.setAttribute('viewBox','0 0 '+W+' '+H); scene.style.height=H+'px';
  scene.innerHTML='';
  var defs=el('defs',{},scene);
  var g=el('radialGradient',{id:'roadGlow',cx:'.5',cy:'.5',r:'.5'},defs);
  el('stop',{offset:'0','stop-color':'#3B6FE0','stop-opacity':'.35'},g); el('stop',{offset:'1','stop-color':'#3B6FE0','stop-opacity':'0'},g);
  /* étoiles */
  var r=rnd(7), stars=el('g',{fill:'#fff'},scene), n=Math.round(W*H/9000);
  for(var i=0;i<n;i++){ var c=el('circle',{cx:(r()*W).toFixed(1),cy:(r()*H*0.8).toFixed(1),r:(0.4+r()*1.1).toFixed(2),opacity:(0.25+r()*0.6).toFixed(2)},stars);
    if(i%7===0&&!RM){ var a=el('animate',{attributeName:'opacity',values:'0.15;0.9;0.15',dur:(2+r()*3).toFixed(1)+'s',repeatCount:'indefinite'},c); } }
  /* route */
  var d;
  if(!mobile){
    var P=function(x,y){ return (x*W).toFixed(1)+' '+(y*H).toFixed(1); };
    d='M'+P(-0.05,0.70)+' C'+P(0.05,0.86)+' '+P(0.12,0.97)+' '+P(0.20,0.90)+
      ' C'+P(0.28,0.83)+' '+P(0.33,0.55)+' '+P(0.43,0.53)+
      ' C'+P(0.52,0.51)+' '+P(0.55,0.70)+' '+P(0.65,0.73)+
      ' C'+P(0.78,0.77)+' '+P(0.92,0.70)+' '+P(1.05,0.52);
  } else {
    var hb=hero?hero.getBoundingClientRect().bottom-screen.getBoundingClientRect().top+screen.scrollTop:220, y0=hb+118;
    var Q=function(x,dy){ return (x*W).toFixed(1)+' '+(y0+dy).toFixed(1); };
    d='M'+Q(-0.08,40)+' C'+Q(0.20,80)+' '+Q(0.35,-35)+' '+Q(0.58,-10)+' C'+Q(0.78,10)+' '+Q(0.92,45)+' '+Q(1.08,-20);
  }
  var rw=mobile?34:clamp(40,W*0.042,62);
  el('path',{d:d,fill:'none',stroke:'url(#roadGlow)','stroke-width':rw*4,'stroke-linecap':'round',opacity:.6},scene);
  el('path',{d:d,fill:'none',stroke:'#24407F','stroke-width':rw+6,'stroke-linecap':'round'},scene);
  el('path',{d:d,fill:'none',stroke:'#0B1631','stroke-width':rw,'stroke-linecap':'round'},scene);
  el('path',{d:d,fill:'none',stroke:'#1A2E60','stroke-width':rw-8,'stroke-linecap':'round',opacity:.5},scene);
  el('path',{d:d,fill:'none',stroke:'#E8EEFF','stroke-width':mobile?2:3,'stroke-dasharray':mobile?'10 10':'18 16','stroke-linecap':'round',opacity:.85},scene);
  path=el('path',{d:d,fill:'none',stroke:'none'},scene); L=path.getTotalLength();

  bw=mobile?84:clamp(84,W*0.08,138); var k=bw/SPRITE.cell; bh=SPRITE.ch*k;
  bus.style.width=bw+'px'; bus.style.height=bh+'px';
  bus.style.backgroundImage='url('+SPRITE.url+')';
  bus.style.backgroundSize=(SPRITE.cols*SPRITE.cell*k)+'px '+(Math.ceil(SPRITE.n/SPRITE.cols)*SPRITE.ch*k)+'px';

  sStart=sAtX(W*(mobile?0.06:0.21)); sStop=sAtX(W*(mobile?0.55:0.555)); sEnd=sAtX(W*(mobile?1.1:0.72));
  var p=path.getPointAtLength(sStop);
  pin.style.left=(p.x+(mobile?0:bw*0.12))+'px'; pin.style.top=(mobile?p.y-bh*0.9:p.y-rw*1.55-bh*0.35)+'px';
}

/* place le car à une distance s sur la route, orienté dans le sens de la route */
function placeBus(s){
  var a=path.getPointAtLength(clamp(s-6,0,L)), b=path.getPointAtLength(clamp(s+6,0,L)), p=path.getPointAtLength(s);
  var phi=Math.atan2((b.y-a.y)/ELEV, b.x-a.x)*180/Math.PI;     /* direction au sol */
  var ang=((90-phi)%360+360)%360, i=Math.round(ang/SPRITE.step)%SPRITE.n, k=bw/SPRITE.cell;
  bus.style.backgroundPosition=(-(i%SPRITE.cols)*SPRITE.cell*k)+'px '+(-Math.floor(i/SPRITE.cols)*SPRITE.ch*k)+'px';
  var x=p.x-bw/2, y=p.y-bh*0.66;
  bus.style.transform='translate('+x.toFixed(1)+'px,'+y.toFixed(1)+'px)';
  return { x:p.x, y:y };
}

function wrapRect(){
  var t=wrap.style.transform; wrap.style.transform='none';
  var r=wrap.getBoundingClientRect(), o=screen.getBoundingClientRect();
  wrap.style.transform=t;
  return { left:r.left-o.left+screen.scrollLeft, top:r.top-o.top+screen.scrollTop, width:r.width, height:r.height };
}
function setMini(R,top,sc){ /* formulaire miniature posé au-dessus du car */
  var tx=top.x-R.width*sc/2, ty=top.y-R.height*sc-4;
  wrap.style.transform='translate('+(tx-R.left).toFixed(1)+'px,'+(ty-R.top).toFixed(1)+'px) scale('+sc.toFixed(4)+')';
}

function finish(){
  cancelAnimationFrame(raf); anim=null;
  wrap.style.transform=''; wrap.style.opacity=''; wrap.style.pointerEvents='';
  bus.style.opacity='0'; pin.style.opacity='1';
}

function play(){
  cancelAnimationFrame(raf);
  build();
  if(RM){ placeBus(sStop); bus.style.opacity='1'; pin.style.opacity='1'; wrap.style.transform=''; wrap.style.opacity=''; return; }
  var R=wrapRect(), sc=clamp(bw*0.6/R.width,.08,.3);
  anim={ t0:performance.now(), R:R, sc:sc };
  wrap.style.pointerEvents='none'; bus.style.opacity='1'; pin.style.opacity='0';
  setMini(R,placeBus(sStart),sc); wrap.style.opacity='1';
  var T1=2.1, T2=0.75, T3=1.6;    /* trajet, envol du formulaire, départ du car */
  function step(now){
    var t=(now-anim.t0)/1000, top;
    pin.style.opacity=String(clamp((t-0.5)/0.6,0,1));
    if(t<T1){
      top=placeBus(sStart+(sStop-sStart)*ease(t/T1)); setMini(R,top,sc);
    } else if(t<T1+T2){
      top=placeBus(sStop);
      var u=easeOut((t-T1)/T2), s=sc+(1-sc)*u;
      var tx0=top.x-R.width*sc/2-R.left, ty0=top.y-R.height*sc-4-R.top;
      wrap.style.transform='translate('+(tx0*(1-u)).toFixed(1)+'px,'+(ty0*(1-u)).toFixed(1)+'px) scale('+s.toFixed(4)+')';
    } else {
      wrap.style.transform=''; wrap.style.pointerEvents='';
      var v=clamp((t-T1-T2-0.15)/T3,0,1);
      placeBus(sStop+(sEnd-sStop)*ease(v));
      bus.style.opacity=String(mobile?1-clamp((v-0.6)/0.4,0,1):1-clamp((v-0.75)/0.25,0,1));
      if(v>=1){ finish(); return; }
    }
    raf=requestAnimationFrame(step);
  }
  raf=requestAnimationFrame(step);
}

var rt=0;
window.addEventListener('resize',function(){ clearTimeout(rt); rt=setTimeout(function(){ if(screen.hidden) return; if(anim){ finish(); } build(); },150); });
new MutationObserver(function(){ if(!screen.hidden) play(); else { cancelAnimationFrame(raf); anim=null; wrap.style.transform=''; wrap.style.pointerEvents=''; } })
  .observe(screen,{attributes:true,attributeFilter:['hidden']});
if(!screen.hidden&&!RM) wrap.style.opacity='0';
var img=new Image(); img.src=SPRITE.url;
function start(){ if(!screen.hidden) play(); }
if(img.complete) start(); else { img.onload=start; img.onerror=start; }
window.UniBusConnexionAnim={ replay:play };
})();
