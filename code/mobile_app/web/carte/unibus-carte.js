/* =========================================================
   UniBus — Carte de supervision (Mapbox GL JS v2.15)
   Utilisation :
     var carte = UniBusCarte.init('#ma-carte', { token: 'pk....' });
   Nécessite : mapbox-gl.js + mapbox-gl.css + unibus-carte.css
   ========================================================= */
(function(global){
  "use strict";

  /* ----- Icônes (SVG inline, aucune dépendance) ----- */
  var ICONS={
    bus:'<path d="M4 11h16M6 16h.01M18 16h.01M5 6h14a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2z"/>',
    search:'<circle cx="11" cy="11" r="8"/><line x1="21" y1="21" x2="16.65" y2="16.65"/>',
    moon:'<path d="M21 12.79A9 9 0 1 1 11.21 3 7 7 0 0 0 21 12.79z"/>',
    sun:'<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.93 4.93l1.41 1.41M17.66 17.66l1.41 1.41M2 12h2M20 12h2M6.34 17.66l-1.41 1.41M19.07 4.93l-1.41 1.41"/>',
    check:'<polyline points="20 6 9 17 4 12"/>',
    'locate-fixed':'<line x1="2" y1="12" x2="5" y2="12"/><line x1="19" y1="12" x2="22" y2="12"/><line x1="12" y1="2" x2="12" y2="5"/><line x1="12" y1="19" x2="12" y2="22"/><circle cx="12" cy="12" r="7"/><circle cx="12" cy="12" r="3"/>',
    maximize:'<path d="M8 3H5a2 2 0 0 0-2 2v3M21 8V5a2 2 0 0 0-2-2h-3M3 16v3a2 2 0 0 0 2 2h3M16 21h3a2 2 0 0 0 2-2v-3"/>',
    layers:'<polygon points="12 2 2 7 12 12 22 7 12 2"/><polyline points="2 17 12 22 22 17"/><polyline points="2 12 12 17 22 12"/>',
    globe:'<circle cx="12" cy="12" r="10"/><line x1="2" y1="12" x2="22" y2="12"/><path d="M12 2a15.3 15.3 0 0 1 4 10 15.3 15.3 0 0 1-4 10 15.3 15.3 0 0 1-4-10 15.3 15.3 0 0 1 4-10z"/>',
    mountain:'<path d="m8 3 4 8 5-5 5 15H2L8 3z"/>'
  };
  function ic(n,extra){ return '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"'+(extra||'')+'>'+(ICONS[n]||'')+'</svg>'; }
  function esc(s){ return String(s==null?'':s).replace(/[&<>"']/g,function(c){ return {'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]; }); }

  /* ----- Données par défaut (identiques au site UniBus) ----- */
  // Lignes de démo : de vrais lieux d'Abidjan (coordonnées approximatives) ; le tracé suit les rues avec routing:true
  var DEFAULT_LINES=[
    {id:'L1',name:'Riviéra – Plateau',colorVar:'--l1',stops:[{id:'RiviraPalmer',name:'Riviéra Palmeraie',latitude:5.37,longitude:-3.955,order:1},{id:'Rivira2carre',name:'Riviéra 2 (carrefour)',latitude:5.352,longitude:-3.974,order:2},{id:'UniversitFHB',name:'Université FHB',latitude:5.346,longitude:-3.987,order:3},{id:'CocodySaintJ',name:'Cocody Saint-Jean',latitude:5.333,longitude:-4.001,order:4},{id:'PlateauCitad',name:'Plateau (Cité administrative)',latitude:5.3245,longitude:-4.018,order:5}]},
    {id:'L2',name:'Angré – Adjamé',colorVar:'--l2',stops:[{id:'AngrChteau',name:'Angré Château',latitude:5.388,longitude:-3.985,order:1},{id:'DeuxPlateaux',name:'Deux Plateaux (Vallons)',latitude:5.36,longitude:-3.996,order:2},{id:'UniversitFHB',name:'Université FHB',latitude:5.346,longitude:-3.987,order:3},{id:'Cituniversit',name:'Cité universitaire Mermoz',latitude:5.34,longitude:-3.995,order:4},{id:'AdjamGare',name:'Adjamé Gare',latitude:5.356,longitude:-4.023,order:5}]},
    {id:'L3',name:'Campus – Treichville',colorVar:'--l3',stops:[{id:'UniversitFHB',name:'Université FHB',latitude:5.346,longitude:-3.987,order:1},{id:'Cituniversit',name:'Cité universitaire Mermoz',latitude:5.34,longitude:-3.995,order:2},{id:'CocodySaintJ',name:'Cocody Saint-Jean',latitude:5.333,longitude:-4.001,order:3},{id:'PlateauCitad',name:'Plateau (Cité administrative)',latitude:5.3245,longitude:-4.018,order:4},{id:'TreichvilleG',name:'Treichville Gare',latitude:5.298,longitude:-4.006,order:5}]},
    {id:'L4',name:'Palmeraie – Adjamé',colorVar:'--l4',stops:[{id:'RiviraPalmer',name:'Riviéra Palmeraie',latitude:5.37,longitude:-3.955,order:1},{id:'AngrChteau',name:'Angré Château',latitude:5.388,longitude:-3.985,order:2},{id:'DeuxPlateaux',name:'Deux Plateaux (Vallons)',latitude:5.36,longitude:-3.996,order:3},{id:'AdjamGare',name:'Adjamé Gare',latitude:5.356,longitude:-4.023,order:4}]}
  ];
  var DEFAULT_BUSES=[
    {no:'03',line:'L1',u:0.25,state:'live', driver:'Koffi Aka'},
    {no:'21',line:'L1',u:0.68,state:'live', driver:'Awa Sanogo'},
    {no:'11',line:'L2',u:0.40,state:'stale',driver:"Yao N'Guessan"},
    {no:'05',line:'L2',u:0.78,state:'live', driver:'Fatou Bamba'},
    {no:'07',line:'L3',u:0.50,state:'live', driver:'Serge Brou'},
    {no:'12',line:'L3',u:0.18,state:'off',  driver:'Nadia Kouamé'},
    {no:'02',line:'L4',u:0.45,state:'live', driver:'Ibrahim Cissé'},
    {no:'14',line:'L4',u:0.82,state:'live', driver:'Aïcha Touré'}
  ];
  var STYLES=[
    {id:'dark-v11',             label:'Nocturne', icon:'moon'},
    {id:'light-v11',            label:'Clair',    icon:'sun'},
    {id:'satellite-streets-v12',label:'Satellite',icon:'globe'},
    {id:'outdoors-v12',         label:'Relief',   icon:'mountain'}
  ];
  var STATE={live:['En direct','--live'],stale:['Non actualisée','--stale'],off:['Hors ligne','--off']};
  var STALE_MS=30000; // §6.4 : au-delà de 30 s sans position → « Non actualisée »

  /* ----- Géométrie le long d'une ligne ----- */
  /* ----- Mesures en mètres le long d'une ligne (pour « prochain arrêt » et temps d'arrivée) ----- */
  function kxy(lat){ return [Math.cos(lat*Math.PI/180)*111320, 110540]; }
  function measure(L){
    var p=L.coords, m=[0], t=0;
    for(var i=1;i<p.length;i++){ var k=kxy(p[i][1]); t+=Math.hypot((p[i][0]-p[i-1][0])*k[0],(p[i][1]-p[i-1][1])*k[1]); m.push(t); }
    L._m=p.length>=2?m:null; L._mlen=t;
    if(L._m) L.stops.forEach(function(s){ s._p=project(L,[+s.longitude,+s.latitude]).along; });
  }
  // Point le plus proche sur le tracé : distance parcourue depuis le départ (m) + écart au tracé (m)
  function project(L,pt){
    var p=L.coords, best={along:0,off:Infinity}; if(!L._m) return best;
    var k=kxy(pt[1]);
    for(var i=1;i<p.length;i++){
      var ax=(p[i-1][0]-pt[0])*k[0], ay=(p[i-1][1]-pt[1])*k[1], bx=(p[i][0]-pt[0])*k[0], by=(p[i][1]-pt[1])*k[1];
      var dx=bx-ax, dy=by-ay, l2=dx*dx+dy*dy, t=l2?Math.max(0,Math.min(1,-(ax*dx+ay*dy)/l2)):0;
      var ox=ax+t*dx, oy=ay+t*dy, off=Math.hypot(ox,oy);
      if(off<best.off) best={along:L._m[i-1]+t*(L._m[i]-L._m[i-1]),off:off};
    }
    return best;
  }

  /* ----- Services Mapbox : itinéraire réel, ordre optimal, temps d'arrivée -----
     (Directions + Optimization, offerts jusqu'à ~100 000 requêtes / mois avec un token public) */
  var MBX='https://api.mapbox.com';
  function ptsStr(pts){ return pts.map(function(c){ return (+c[0]).toFixed(6)+','+(+c[1]).toFixed(6); }).join(';'); }
  function getJSON(url){ return fetch(url).then(function(r){ return r.json(); }).then(function(j){ if(j.code!=='Ok') throw new Error(j.message||j.code||'Mapbox'); return j; }); }
  /** Itinéraire par les routes entre des points dans l'ordre (2 à 25). Résultat gardé 7 jours dans le navigateur. */
  function route(pts,token){
    if(!token||pts.length<2||pts.length>25) return Promise.reject(new Error('Itinéraire : 2 à 25 points'));
    var key='ubc-route:'+ptsStr(pts);
    try{ var c=JSON.parse(localStorage.getItem(key)); if(c&&Date.now()-c.t<7*864e5) return Promise.resolve(c.r); }catch(e){}
    return getJSON(MBX+'/directions/v5/mapbox/driving/'+ptsStr(pts)+'?geometries=geojson&overview=full&access_token='+encodeURIComponent(token)).then(function(j){
      var R=j.routes[0], r={ coords:R.geometry.coordinates, distance:R.distance, duration:R.duration, legs:R.legs.map(function(l){ return {distance:l.distance,duration:l.duration}; }) };
      try{ localStorage.setItem(key,JSON.stringify({t:Date.now(),r:r})); }catch(e){}
      return r;
    });
  }
  /** Meilleur ordre de passage (3 à 12 points) : le premier et le dernier restent fixes. order = index d'entrée dans l'ordre de visite. */
  function optimize(pts,token){
    if(!token||pts.length<3||pts.length>12) return Promise.reject(new Error('Optimisation : 3 à 12 points'));
    return getJSON(MBX+'/optimized-trips/v1/mapbox/driving/'+ptsStr(pts)+'?source=first&destination=last&roundtrip=false&access_token='+encodeURIComponent(token)).then(function(j){
      var order=[]; j.waypoints.forEach(function(w,i){ order[w.waypoint_index]=i; });
      return { order:order, distance:j.trips[0].distance, duration:j.trips[0].duration };
    });
  }
  /** Temps de trajet (secondes) entre deux points, avec le trafic quand Mapbox le connaît. Gardé 60 s. */
  var etaCache={};
  function eta(from,to,token){
    var key=ptsStr([from,to]).replace(/(\.\d{3})\d+/g,'$1'), c=etaCache[key];
    if(c&&Date.now()-c.t<60000) return Promise.resolve(c.s);
    return getJSON(MBX+'/directions/v5/mapbox/driving-traffic/'+ptsStr([from,to])+'?overview=false&access_token='+encodeURIComponent(token)).then(function(j){
      var s=j.routes[0].duration; etaCache[key]={t:Date.now(),s:s}; return s;
    });
  }
  function fmtDur(s){ if(s==null||!isFinite(s)) return '—'; if(s<60) return '< 1 min'; var m=Math.round(s/60); return m<60?m+' min':Math.floor(m/60)+' h '+String(m%60).padStart(2,'0'); }
  function fmtKm(m){ return (m/1000).toLocaleString('fr-FR',{maximumFractionDigits:1})+' km'; }
  function clockIn(s){ var d=new Date(Date.now()+s*1000); return d.toLocaleTimeString('fr-FR',{hour:'2-digit',minute:'2-digit'}); }

  function prep(L){ var c=[0],t=0,p=L.coords; for(var i=1;i<p.length;i++){ t+=Math.hypot(p[i][0]-p[i-1][0],p[i][1]-p[i-1][1]); c.push(t);} L._cum=c; L._len=t||1; }
  function posAt(L,u){ u=((u%1)+1)%1; var d=u*L._len,c=L._cum,p=L.coords; for(var i=1;i<c.length;i++){ if(d<=c[i]){ var s=(c[i]-c[i-1])||1,f=(d-c[i-1])/s; return [p[i-1][0]+(p[i][0]-p[i-1][0])*f, p[i-1][1]+(p[i][1]-p[i-1][1])*f]; } } return p[p.length-1]; }

  function init(target, opts){
    opts=opts||{};
    var root=typeof target==='string'?document.querySelector(target):target;
    if(!root) throw new Error('UniBusCarte : conteneur introuvable ('+target+')');
    if(!global.mapboxgl) throw new Error('UniBusCarte : charger mapbox-gl.js avant unibus-carte.js');
    if(!opts.token) console.warn('UniBusCarte : aucun token Mapbox fourni (option "token").');

    var simulate=opts.simulate!==false;
    var RM=global.matchMedia && global.matchMedia('(prefers-reduced-motion:reduce)').matches;
    var curStyle=opts.style||'dark-v11';
    var map, buses=[], byNo={}, raf=0, listeners=[], openPopups=[];
    var MAX_POPUPS=opts.maxPopups||3;
    // Cars 3D sur la carte (module unibus-car3d.js) + bouton « Voir le car en 3D » (page car-3d-unibus-seul.html)
    var CAR3D_OK=!!global.UniBusCar3D, mode3d=CAR3D_OK && opts.buses3d!==false;
    var CAR3D_URL=opts.car3dUrl===undefined?'car-3d-unibus-seul.html':opts.car3dUrl;

    root.classList.add('unibus-carte');
    if(opts.height) root.style.setProperty('--ubc-height',opts.height);

    /* ----- Thème clair / sombre ----- */
    function wantDark(){
      var t=opts.theme||'auto';
      if(t==='dark') return true; if(t==='light') return false;
      var h=document.documentElement.getAttribute('data-theme');
      if(h==='dark'||h==='light') return h==='dark';
      return !!(global.matchMedia && global.matchMedia('(prefers-color-scheme:dark)').matches);
    }
    function applyTheme(){ root.setAttribute('data-theme',wantDark()?'dark':'light'); if(map) recolor(); }
    function cssv(n){ return getComputedStyle(root).getPropertyValue(n).trim(); }

    /* ----- Structure HTML ----- */
    var stylesHtml=STYLES.map(function(s){ return '<button type="button" class="m-opt'+(s.id===curStyle?' on':'')+'" data-s="'+s.id+'">'+ic(s.icon)+s.label+'<span class="ck">'+ic('check')+'</span></button>'; }).join('');
    root.innerHTML=
      (opts.toolbar===false?'':'<div class="ubc-bar">'
        +'<button type="button" class="ubc-btn" data-act="recenter">'+ic('locate-fixed')+'<span>Recentrer</span></button>'
        +'<button type="button" class="ubc-btn primary" data-act="full">'+ic('maximize')+'<span>Plein écran</span></button></div>')
      +'<div class="map-shell">'
        +'<div class="ubc-map"></div>'
        +'<div class="m-ov m-tl"><div class="m-glass m-search">'+ic('search')+'<input type="search" placeholder="Rechercher un bus…" aria-label="Rechercher un bus"></div></div>'
        +'<div class="m-ov m-tr">'
          +'<div class="m-glass m-count">'+ic('bus')+'<b class="ubc-count">0</b><span class="m-count-lbl">&nbsp;bus en circulation</span></div>'
          +(CAR3D_OK?'<button type="button" class="m-glass m-3d" aria-pressed="'+mode3d+'" title="Cars en 3D sur la carte">3D</button>':'')
          +'<div style="position:relative">'
            +'<button type="button" class="m-layers" aria-label="Fond de carte">'+ic('layers')+'</button>'
            +'<div class="m-glass m-menu" hidden><div class="mh">Fond de carte</div>'+stylesHtml
            +'<div class="sep"></div><div class="mh">Lignes</div><div class="ubc-filters"></div></div>'
          +'</div>'
        +'</div>'
        +'<div class="m-ov m-bl m-glass m-legend"><div class="lh">État de la position</div>'
          +'<div class="lr"><span class="dot" style="background:var(--live)"></span>En direct</div>'
          +'<div class="lr"><span class="dot" style="background:var(--stale)"></span>Non actualisée</div>'
          +'<div class="lr"><span class="dot" style="background:var(--off)"></span>Hors ligne</div></div>'
        +'<div class="ubc-notice" role="status" aria-live="polite"></div>'
        +'<div class="m-glass ubc-status" role="status" hidden></div>'
      +'</div>';
    applyTheme();
    var $=function(s){ return root.querySelector(s); };
    var shell=$('.map-shell'), menu=$('.m-menu');

    /* ----- Lignes et arrêts -----
       Une ligne : { id, name, color?, colorVar?, coords?:[[lng,lat],…], stops?:[{ id, name, latitude, longitude, order }] }
       Sans coords, le tracé est déduit des arrêts dans l'ordre (comme le backend UniBus). */
    var LINES=[], lineById={};
    function normLines(list){
      LINES=(list||[]).map(function(l){
        var stops=(l.stops||[]).slice().sort(function(a,b){ return (a.order||a.stopOrder||0)-(b.order||b.stopOrder||0); });
        var coords=(l.coords&&l.coords.length)?l.coords:stops.map(function(s){ return [s.longitude,s.latitude]; });
        var L={id:String(l.id),name:l.name||'Ligne',color:l.color,colorVar:l.colorVar,coords:coords,stops:stops,_hidden:false};
        if(coords.length>=2) prep(L); else L._len=0;
        measure(L);
        return L;
      });
      lineById={}; LINES.forEach(function(L){ lineById[L.id]=L; });
      if(opts.routing) routeLines();
    }
    /* Remplace les traits droits entre arrêts par le vrai trajet routier (option routing:true) */
    function routeLines(){
      LINES.forEach(function(L){
        if(L.stops.length<2 || L.stops.length>25) return;
        route(L.stops.map(function(s){ return [+s.longitude,+s.latitude]; }),opts.token).then(function(r){
          if(lineById[L.id]!==L) return;                 // lignes remplacées entre-temps
          L.coords=r.coords; L.dist=r.distance; L.dur=r.duration; L.legs=r.legs; L.routed=true;
          prep(L); measure(L);
          var src=map&&map.getSource(sid(L));
          if(src) src.setData({type:'Feature',properties:{},geometry:{type:'LineString',coordinates:L.coords}}); else if(map) drawRoutes();
          buildFilters(); openPopups.forEach(function(b){ if(b.line===L) refreshEta(b); });
          emit('route',L);
        }).catch(function(e){ console.warn('UniBusCarte : itinéraire indisponible pour « '+L.name+' » ('+e.message+'), tracé en ligne droite.'); });
      });
    }
    normLines(opts.lines||(simulate?DEFAULT_LINES:[]));
    function lineColor(L){ return L.color || (L.colorVar?cssv(L.colorVar):'') || cssv('--primary'); }
    function sid(L){ return 'ubcl-'+L.id; }
    function dist2(a,b){ var dx=(a[0]-b[0])*Math.cos(b[1]*Math.PI/180), dy=a[1]-b[1]; return dx*dx+dy*dy; }
    function nearestStop(b){ var L=b.line; if(!L||!L.stops.length) return null; var p=busPos(b), best=null, bd=Infinity;
      L.stops.forEach(function(s){ var d=dist2(p,[s.longitude,s.latitude]); if(d<bd){ bd=d; best=s; } }); return best; }
    /* Prochain arrêt : premier arrêt situé plus loin sur le tracé que le bus (la ligne est
       parcourue dans l'ordre de ses arrêts). */
    function nextStopOf(b){
      var L=b.line; if(!L||!L.stops.length||!L._m) return null;
      var pr=project(L,busPos(b));
      for(var i=0;i<L.stops.length;i++){ if(L.stops[i]._p>pr.along+25) return {stop:L.stops[i],along:pr.along,terminus:i===L.stops.length-1}; }
      return {stop:L.stops[L.stops.length-1],along:pr.along,terminus:true,arrived:true};
    }
    function stopInfo(b){
      if(b.nextStop) return ['Prochain arrêt',b.nextStop];
      var n=nextStopOf(b); if(n) return [n.arrived?'Terminus atteint':(n.terminus?'Prochain arrêt (terminus)':'Prochain arrêt'), n.stop.name];
      var s=nearestStop(b); if(s) return ['Arrêt le plus proche',s.name];
      var L=b.line; return ['Prochain arrêt', L?(L.name.split(' – ')[1]||L.name):'—'];
    }
    // Vitesse de référence (m/s) : celle du bus s'il roule, sinon la moyenne du trajet calculé, sinon 20 km/h
    function refSpeed(b){ var L=b.line; if(b.spd!=null&&b.spd>5) return b.spd/3.6; if(L&&L.dist&&L.dur) return L.dist/L.dur; return 20/3.6; }

    /* ----- Carte Mapbox ----- */
    // Mapbox v2.15 + globe : pendant le chargement d'un fond de carte, le calcul de transparence des
    // marqueurs/fiches lit l'« atmosphère » avant qu'elle soit prête (erreur interne sans effet visible).
    // On protège ce calcul une seule fois pour toute la page.
    [mapboxgl.Marker,mapboxgl.Popup].forEach(function(C){ var p=C&&C.prototype; if(!p||p.__ubcSafe) return; p.__ubcSafe=true;
      ['_evaluateOpacity','_updateOpacity'].forEach(function(k){ var o=p[k]; if(typeof o==='function') p[k]=function(){ try{ return o.apply(this,arguments); }catch(e){} }; }); });
    mapboxgl.accessToken=opts.token;
    map=new mapboxgl.Map({ container:$('.ubc-map'), style:'mapbox://styles/mapbox/'+curStyle, center:opts.center||[-3.992,5.352], zoom:opts.zoom||11.4, attributionControl:true, trackResize:false,
      // Globe 3D quand on dézoome (comme le portail admin) ; projection:'mercator' pour une carte plate
      projection:opts.projection||'globe' });
    map.addControl(new mapboxgl.NavigationControl({showCompass:false}),'bottom-right');
    map.on('style.load',function(){ drawn=[]; drawRoutes(); addCarLayer(); });
    map.once('load',function(){ recenter(true); });

    function stopsGeoJSON(){
      var feats=[], seen={};
      LINES.forEach(function(L){ if(L._hidden) return; L.stops.forEach(function(s){
        var k=s.id||(s.longitude+','+s.latitude);
        if(seen[k]){ seen[k].properties.lines+=' · '+L.name; return; }
        var f={type:'Feature',properties:{id:String(k),name:s.name,lines:L.name,color:lineColor(L)},geometry:{type:'Point',coordinates:[s.longitude,s.latitude]}};
        seen[k]=f; feats.push(f);
      }); });
      return {type:'FeatureCollection',features:feats};
    }
    var drawn=[];                               // sources de lignes ajoutées (pour pouvoir les retirer)
    function removeRoutes(){
      ['ubc-stops-label','ubc-stops'].forEach(function(id){ if(map.getLayer(id)) map.removeLayer(id); });
      if(map.getSource('ubc-stops')) map.removeSource('ubc-stops');
      drawn.forEach(function(id){ [id+'-halo',id].forEach(function(l){ if(map.getLayer(l)) map.removeLayer(l); }); if(map.getSource(id)) map.removeSource(id); });
      drawn=[];
    }
    /* Ajoute les tracés + arrêts ; si le fond de carte n'est pas encore prêt, réessaie dès qu'il l'est */
    function drawRoutes(){
      try{ removeRoutes(); addRoutes(); }
      catch(e){ map.once('styledata',function(){ setTimeout(drawRoutes,0); }); }
    }
    function addRoutes(){
      LINES.forEach(function(L){
        if(L.coords.length<2 || map.getSource(sid(L))) return;
        var c=lineColor(L), vis=L._hidden?'none':'visible';
        map.addSource(sid(L),{type:'geojson',data:{type:'Feature',properties:{},geometry:{type:'LineString',coordinates:L.coords}}});
        map.addLayer({id:sid(L)+'-halo',type:'line',source:sid(L),layout:{'line-cap':'round','line-join':'round',visibility:vis},paint:{'line-color':c,'line-width':8,'line-opacity':0.25,'line-blur':2}});
        drawn.push(sid(L));
        map.addLayer({id:sid(L),type:'line',source:sid(L),layout:{'line-cap':'round','line-join':'round',visibility:vis},paint:{'line-color':c,'line-width':3.4}});
      });
      if(!map.getSource('ubc-stops')){
        map.addSource('ubc-stops',{type:'geojson',data:stopsGeoJSON()});
        map.addLayer({id:'ubc-stops',type:'circle',source:'ubc-stops',paint:{'circle-radius':['interpolate',['linear'],['zoom'],10,3,15,6.5],'circle-color':'#fff','circle-stroke-width':2.4,'circle-stroke-color':['get','color']}});
        map.addLayer({id:'ubc-stops-label',type:'symbol',source:'ubc-stops',minzoom:13.2,
          layout:{'text-field':['get','name'],'text-size':11.5,'text-offset':[0,1.15],'text-anchor':'top','text-font':['DIN Pro Medium','Arial Unicode MS Regular'],'text-optional':true},
          paint:{'text-color':curStyle==='light-v11'||curStyle==='outdoors-v12'?'#0F1B2D':'#F3F7FC','text-halo-color':curStyle==='light-v11'||curStyle==='outdoors-v12'?'#FFFFFF':'#0B1220','text-halo-width':1.4}});
      } else { map.getSource('ubc-stops').setData(stopsGeoJSON()); }
    }
    function refreshStops(){ var s=map.getSource('ubc-stops'); if(s) s.setData(stopsGeoJSON()); }
    /* Bus en approche d'un arrêt : bus dont la ligne dessert l'arrêt et qui ne l'ont pas encore dépassé.
       Temps = distance restante sur le tracé ÷ vitesse de référence (estimation). */
    function arrivals(stopKey){
      var out=[];
      buses.forEach(function(b){
        var L=b.line; if(!L||!L._m||b._hidden||b.state==='off') return;
        var s=L.stops.filter(function(x){ return String(x.id||(x.longitude+','+x.latitude))===stopKey; })[0]; if(!s) return;
        var pr=project(L,busPos(b)); if(s._p<=pr.along+25) return;
        out.push({b:b,s:(s._p-pr.along)/refSpeed(b)});
      });
      return out.sort(function(a,c){ return a.s-c.s; }).slice(0,3);
    }
    map.on('click','ubc-stops',function(e){ var f=e.features&&e.features[0]; if(!f) return;
      var arr=arrivals(f.properties.id);
      var list=arr.length?arr.map(function(a){ return '<div class="pp-arr"><span class="pp-no sm" style="background:'+lineColor(a.b.line)+'">'+esc(a.b.no)+'</span><span>'+esc(a.b.line.name)+'</span><b>~'+fmtDur(a.s)+'</b><small>'+clockIn(a.s)+'</small></div>'; }).join('')
        :'<div class="pp-l">Aucun bus en approche pour le moment.</div>';
      new mapboxgl.Popup({offset:10,closeButton:true,maxWidth:'270px'}).setLngLat(f.geometry.coordinates)
        .setHTML('<div class="pp pp-stop"><span class="pp-k">Arrêt</span><b>'+esc(f.properties.name)+'</b><span class="pp-l">'+esc(f.properties.lines)+'</span>'
          +'<span class="pp-k" style="margin-top:9px">Prochains bus (estimation)</span>'+list+'</div>').addTo(map); });
    map.on('mouseenter','ubc-stops',function(){ map.getCanvas().style.cursor='pointer'; });
    map.on('mouseleave','ubc-stops',function(){ map.getCanvas().style.cursor=''; });
    function recolor(){
      LINES.forEach(function(L){ var c=lineColor(L); ['-halo',''].forEach(function(s){ if(map.getLayer(sid(L)+s)) map.setPaintProperty(sid(L)+s,'line-color',c); }); });
      refreshStops(); buses.forEach(paintMarker); buildFilters();
    }
    function setStatus(text){ var n=$('.ubc-status'); if(!text){ n.hidden=true; return; } n.textContent=text; n.hidden=false; }

    /* ----- Bus ----- */
    function paintMarker(b){
      var el=b.el, ring=cssv(STATE[b.state]?STATE[b.state][1]:'--live');
      var col=b.state==='off'?'#8A94A6':(b.line?lineColor(b.line):cssv('--primary'));
      el.className='bus-marker'+(b.state==='off'?' off':'')+(mode3d?' as3d':'');
      el.innerHTML='<div class="bm-no" style="background:'+ring+'">'+esc(b.no)+'</div><div class="bm-circle" style="border-color:'+ring+'">'
        +'<svg viewBox="0 0 24 24" fill="none" stroke="'+col+'" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round">'+ICONS.bus+'</svg></div>';
    }
    /* Cap du bus (degrés, 0 = nord) : donné par l'API, sinon calculé d'après son déplacement ou le tracé */
    function bearing(a,c){ var r=Math.PI/180, y=Math.sin((c[0]-a[0])*r)*Math.cos(c[1]*r), x=Math.cos(a[1]*r)*Math.sin(c[1]*r)-Math.sin(a[1]*r)*Math.cos(c[1]*r)*Math.cos((c[0]-a[0])*r); return (Math.atan2(y,x)/r+360)%360; }
    function routeHeading(b){ var L=b.line; if(!L||!L._cum) return null; var u=b.lngLat?null:b.u; if(u!=null) return bearing(posAt(L,u),posAt(L,u+0.002));
      if(!L._m) return null; var p=project(L,b.lngLat), m=L._m; for(var i=1;i<m.length;i++){ if(m[i]>=p.along) return bearing(L.coords[i-1],L.coords[i]); } return null; }
    function trackHeading(b,ll){ if(b._fixedHdg) return; var prev=b._last; b._last=ll; if(!prev) return; var k=kxy(ll[1]), d=Math.hypot((ll[0]-prev[0])*k[0],(ll[1]-prev[1])*k[1]); if(d<1.5){ b._last=prev; return; } b._hdg=bearing(prev,ll); }
    function busPos(b){ return b.lngLat || (b.line&&b.line._cum?posAt(b.line,b.u):map.getCenter().toArray()); }
    function addBus(d){
      var L=d.line!=null?(lineById[String(d.line)]||null):null;
      var b={no:String(d.no), line:L, u:d.u!=null?d.u:Math.random(), state:d.state||'live', driver:d.driver||'—',
             spd:d.speed, nextStop:d.nextStop,
             sp:0.000018+Math.random()*0.000012, lngLat:d.lng!=null?[d.lng,d.lat]:null, seen:Date.now()};
      if(b.spd==null && simulate) b.spd=b.state==='off'?0:16+Math.floor(Math.random()*18);
      b.el=document.createElement('div'); paintMarker(b);
      b.el.addEventListener('click',function(ev){ ev.stopPropagation(); togglePopup(b); });
      b.marker=new mapboxgl.Marker({element:b.el,offset:mode3d?[0,-22]:[0,0]}).setLngLat(busPos(b)).addTo(map);
      if(d.heading!=null){ b._hdg=d.heading; b._fixedHdg=true; } else { var rh=routeHeading(b); if(rh!=null) b._hdg=rh; }
      if(L && L._hidden){ b._hidden=true; b.el.style.display='none'; }
      buses.push(b); byNo[b.no]=b; return b;
    }
    function updateCount(){ var n=buses.filter(function(b){ return b.state!=='off' && !b._hidden; }).length; $('.ubc-count').textContent=n; }

    /* ----- Fiches bus (popups) -----
       - une seule fiche par bus : re-cliquer sur le bus la ferme
       - MAX_POPUPS fiches (3 par défaut) ouvertes en même temps : pour en voir
         une autre, il faut d'abord en fermer une (bouton ×)
       - la fiche suit le bus quand il se déplace */
    function notice(msg){ var n=$('.ubc-notice'); n.textContent=msg; n.classList.add('show'); clearTimeout(n._t); n._t=setTimeout(function(){ n.classList.remove('show'); },3200); }
    function popupHtml(b){
      var s=STATE[b.state]||STATE.live, lc=b.line?lineColor(b.line):cssv('--primary');
      return '<div class="pp">'+(CAR3D_URL?'<button type="button" class="pp-3d" data-no="'+esc(b.no)+'">'+ic('bus')+' Voir le car en 3D</button>':'')+'<div class="pp-top"><div class="pp-no" style="background:'+lc+'">'+esc(b.no)+'</div><div><b>Bus '+esc(b.no)+'</b><span>'+esc(b.line?b.line.name:'Hors ligne')+'</span></div></div>'
        +'<div class="pp-grid"><div><span>Chauffeur</span><b>'+esc(b.driver)+'</b></div><div><span>Vitesse</span><b>'+(b.spd==null?'—':esc(Math.round(b.spd))+' km/h')+'</b></div>'
        +'<div><span>'+stopInfo(b)[0]+'</span><b>'+esc(stopInfo(b)[1])+'</b></div><div><span>Position</span><b style="color:var('+s[1]+')">'+s[0]+'</b></div></div>'
        +(b._eta?'<div class="pp-eta"><span>Arrivée estimée</span><b>'+(b._eta.arrived?'Arrivé au terminus':'~'+fmtDur(b._eta.s)+' <small>· vers '+clockIn(b._eta.s)+'</small>')+'</b>'
          +(b._eta.arrived?'':'<em>'+(b._eta.src==='trafic'?'Itinéraire routier avec trafic':'Estimation selon la vitesse')+'</em>')+'</div>':'')
        +'</div>';
    }
    /* Temps d'arrivée au prochain arrêt : estimation immédiate, puis calcul Mapbox avec trafic */
    function repaintPopup(b){ if(b.popup) b.popup.setHTML(popupHtml(b)); }
    function refreshEta(b){
      if(!b.popup) return;
      var n=nextStopOf(b); if(!n){ b._eta=null; repaintPopup(b); return; }
      if(n.arrived){ b._eta={arrived:true}; repaintPopup(b); return; }
      var rough=Math.max(0,n.stop._p-n.along)/refSpeed(b);
      if(!b._eta||b._eta.src!=='trafic'||b._eta.stop!==n.stop) b._eta={s:rough,src:'estimation',stop:n.stop};
      repaintPopup(b);
      if(!opts.token||opts.eta===false) return;
      eta(busPos(b),[+n.stop.longitude,+n.stop.latitude],opts.token).then(function(sec){
        if(b.popup && nextStopOf(b) && nextStopOf(b).stop===n.stop){ b._eta={s:sec,src:'trafic',stop:n.stop}; repaintPopup(b); }
      }).catch(function(){});
    }
    function closePopup(b){ if(b.popup) b.popup.remove(); }
    function openPopup(b){
      if(b.popup) return true;                       // déjà ouverte : pas de doublon
      if(openPopups.length>=MAX_POPUPS){
        notice(MAX_POPUPS+' fiches maximum — fermez-en une pour en afficher une autre.');
        return false;
      }
      var p=new mapboxgl.Popup({offset:26,closeButton:true,closeOnClick:false,maxWidth:'260px'})
        .setLngLat(busPos(b)).setHTML(popupHtml(b)).addTo(map);
      p.on('close',function(){ if(b.popup===p){ b.popup=null; openPopups.splice(openPopups.indexOf(b),1); } });
      b.popup=p; openPopups.push(b);
      refreshEta(b);
      emit('busclick',b);
      return true;
    }
    function togglePopup(b){ if(b.popup) closePopup(b); else openPopup(b); }

    /* ----- Animation (mode démo) ----- */
    function animate(){
      var last=performance.now();
      function frame(now){ var dt=Math.min(80,now-last); last=now;
        if(!visible()){ raf=requestAnimationFrame(frame); return; }   // carte cachée : on ne recalcule rien
        if(!RM) buses.forEach(function(b){ if(b.state==='off'||b._hidden||b.lngLat||!b.line||!b.line._cum) return; b.u=(b.u+b.sp*dt)%1; var ll=posAt(b.line,b.u); b.marker.setLngLat(ll); trackHeading(b,ll); if(b.popup) b.popup.setLngLat(ll); });
        if(!simulate){ var t=Date.now(); buses.forEach(function(b){ if(b.state==='live' && t-b.seen>STALE_MS){ b.state='stale'; paintMarker(b); updateCount(); } }); }
        raf=requestAnimationFrame(frame);
      }
      raf=requestAnimationFrame(frame);
    }

    /* ----- Filtres par ligne ----- */
    function setLineVisible(L,vis){
      L._hidden=!vis;
      ['-halo',''].forEach(function(sfx){ if(map.getLayer(sid(L)+sfx)) map.setLayoutProperty(sid(L)+sfx,'visibility',vis?'visible':'none'); });
      refreshStops();
      buses.forEach(function(b){ if(b.line===L){ b._hidden=!vis; b.el.style.display=vis?'':'none'; if(!vis) closePopup(b); } });
      updateCount();
    }
    function buildFilters(){
      var mf=$('.ubc-filters'); mf.innerHTML='';
      LINES.forEach(function(L){
        var ch=document.createElement('button'); ch.type='button'; ch.className='m-opt'+(L._hidden?' chip-off':' on');
        ch.innerHTML='<span style="width:10px;height:10px;border-radius:3px;background:'+lineColor(L)+';flex:0 0 auto"></span><span class="ubc-ln">'+esc(L.name)
          +(L.dist&&L.dur?'<small>'+fmtKm(L.dist)+' · ~'+fmtDur(L.dur)+'</small>':'')+'</span><span class="ck">'+ic('check')+'</span>';
        ch.addEventListener('click',function(e){ e.stopPropagation(); var off=ch.classList.toggle('chip-off'); ch.classList.toggle('on',!off); setLineVisible(L,!off); });
        mf.appendChild(ch);
      });
    }

    /* ----- Contrôles ----- */
    /* ----- Caméra protégée -----
       Mapbox se dérègle (NaN) si on lui donne une position/zoom invalide (bornes vides,
       carte cachée…). On ne lui envoie donc que des valeurs vérifiées, et on garde la
       dernière bonne position pour la rétablir si besoin. */
    function okLL(c){ return !!c && isFinite(c[0]) && isFinite(c[1]) && Math.abs(c[0])<=180 && Math.abs(c[1])<=90; }
    function allBounds(){ var b=new mapboxgl.LngLatBounds(), n=0;
      function add(c){ if(okLL(c)){ b.extend(c); n++; } }
      LINES.forEach(function(L){ if(L._hidden) return; L.coords.forEach(add); L.stops.forEach(function(st){ add([+st.longitude,+st.latitude]); }); });
      buses.forEach(function(x){ if(x.lngLat && !x._hidden) add(x.lngLat); });
      return n?b:null; }
    var good={ center:opts.center||[-3.992,5.352], zoom:opts.zoom||11.4, bearing:0, pitch:0 };
    function camOk(){ try{ var c=map.getCenter(), z=map.getZoom(); return isFinite(c.lng)&&isFinite(c.lat)&&isFinite(z); }catch(e){ return false; } }
    function heal(){
      if(camOk()) return;
      try{ map.stop(); }catch(e){}
      var t=map.transform;                       // caméra déréglée : on la remet à la main
      try{ t.center=new mapboxgl.LngLat(good.center[0],good.center[1]); }catch(e){}
      try{ t.zoom=good.zoom; }catch(e){}
      try{ t.center=new mapboxgl.LngLat(good.center[0],good.center[1]); }catch(e){}
      try{ map.resize(); }catch(e){}
      try{ map.jumpTo(good); }catch(e){}
      try{ map.triggerRepaint(); }catch(e){}
    }
    map.on('moveend',function(){ if(camOk()){ var c=map.getCenter(); good={ center:[c.lng,c.lat], zoom:map.getZoom(), bearing:map.getBearing(), pitch:map.getPitch() }; } });
    function moveTo(cam,instant){
      if(!cam||!okLL(cam.center)||!isFinite(cam.zoom)) return;
      try{ if(instant) map.jumpTo(cam); else map.easeTo(Object.assign({duration:700},cam)); }catch(e){ heal(); }
    }
    function recenter(instant){
      if(typeof visible==='function' && !visible()){ pendingFit=true; return; }
      var b=allBounds(); if(!b) return;
      var w=shell.clientWidth, h=shell.clientHeight, pad=Math.max(0,Math.min(46,Math.floor(Math.min(w,h)/5)));
      var cam=null; try{ cam=map.cameraForBounds(b,{padding:pad,maxZoom:13}); }catch(e){}
      if(cam){ var c=cam.center; moveTo({ center:Array.isArray(c)?c:[c.lng,c.lat], zoom:cam.zoom, bearing:0 },instant); }
    }
    function flyToBus(b){ var p=busPos(b); if(!okLL(p)) return; try{ map.flyTo({center:p,zoom:14}); }catch(e){ heal(); } }
    function toggleFull(){ if(document.fullscreenElement){ document.exitFullscreen(); } else if(shell.requestFullscreen){ shell.requestFullscreen().then(function(){ setTimeout(safeResize,200); }).catch(function(){}); } }
    function setStyle(id){ curStyle=id; menu.querySelectorAll('.m-opt[data-s]').forEach(function(x){ x.classList.toggle('on',x.getAttribute('data-s')===id); }); map.setStyle('mapbox://styles/mapbox/'+id); }

    $('.m-layers').addEventListener('click',function(e){ e.stopPropagation(); menu.hidden=!menu.hidden; });
    menu.addEventListener('click',function(e){ e.stopPropagation(); var b=e.target.closest('.m-opt[data-s]'); if(b) setStyle(b.getAttribute('data-s')); });
    function closeMenu(){ if(!menu.hidden) menu.hidden=true; }
    document.addEventListener('click',closeMenu);
    var rb=root.querySelector('[data-act="recenter"]'), fb=root.querySelector('[data-act="full"]');
    if(rb) rb.addEventListener('click',function(){ recenter(false); });
    if(fb) fb.addEventListener('click',toggleFull);
    function safeResize(){ if(!visible()) return; heal(); try{ map.resize(); }catch(e){} heal(); }
    function onFs(){ setTimeout(safeResize,150); }

    /* ----- Cars 3D sur la carte ----- */
    function addCarLayer(){
      if(!CAR3D_OK || map.getLayer('unibus-cars-3d')) return;
      try{
        map.addLayer(UniBusCar3D.createLayer({ id:'unibus-cars-3d', palette:opts.palette3d||'blanc', lengthPx:opts.car3dLengthPx||46,
          getBuses:function(){ return !mode3d?[]:buses.filter(function(b){ return !b._hidden; }).map(function(b){ return { lngLat:busPos(b), heading:b._hdg||0 }; }); } }));
      }catch(e){ console.warn('UniBusCarte : cars 3D indisponibles ('+e.message+')'); CAR3D_OK=false; mode3d=false; }
    }
    function setMode3d(on){
      mode3d=!!on && CAR3D_OK;
      var bt=$('.m-3d'); if(bt){ bt.setAttribute('aria-pressed',mode3d); }
      buses.forEach(function(b){ b.el.classList.toggle('as3d',mode3d); b.marker.setOffset(mode3d?[0,-22]:[0,0]); });
      try{ map.easeTo({pitch:mode3d?55:0,duration:700}); }catch(e){}
      map.triggerRepaint();
    }
    var b3d=$('.m-3d'); if(b3d) b3d.addEventListener('click',function(e){ e.stopPropagation(); setMode3d(!mode3d); });
    map.once('load',function(){ if(mode3d) try{ map.easeTo({pitch:55,duration:0}); }catch(e){} });
    // le calque se redessine à chaque image tant qu'il y a des bus en mode 3D
    (function loop3d(){ if(mode3d && buses.length && visible()) map.triggerRepaint(); requestAnimationFrame(loop3d); })();

    /* ----- Fenêtre « Voir le car en 3D » ----- */
    function open3D(no){
      var b=byNo[no]; if(!b||!CAR3D_URL) return;
      var old=$('.ubc-car3d'); if(old) old.remove();
      var w=document.createElement('div'); w.className='ubc-car3d m-glass';
      w.innerHTML='<div class="c3-h"><b>Bus '+esc(b.no)+'</b><span>'+esc(b.line?b.line.name:'')+'</span><button type="button" aria-label="Fermer">×</button></div>'
        +'<iframe title="Car 3D" src="'+CAR3D_URL+(CAR3D_URL.indexOf('?')>-1?'&':'?')+'angle=320"></iframe><p>Glisser pour tourner le car</p>';
      shell.appendChild(w);
      var close=function(){ w.remove(); document.removeEventListener('keydown',esc3); };
      function esc3(e){ if(e.key==='Escape') close(); }
      w.querySelector('button').onclick=close; document.addEventListener('keydown',esc3);
    }
    shell.addEventListener('click',function(e){ var t=e.target.closest&&e.target.closest('.pp-3d'); if(t){ e.stopPropagation(); open3D(t.getAttribute('data-no')); } });
    document.addEventListener('fullscreenchange',onFs);
    var ms=$('.m-search input');
    ms.addEventListener('keydown',function(e){ if(e.key!=='Enter') return; var q=ms.value.replace(/\D/g,''); if(!q) return;
      var b=buses.filter(function(x){ return x.no.indexOf(q)>-1 && !x._hidden; })[0];
      if(b){ flyToBus(b); openPopup(b); } });

    /* Suivi du thème de la page hôte */
    var mo=new MutationObserver(applyTheme); mo.observe(document.documentElement,{attributes:true,attributeFilter:['data-theme']});
    var mq=global.matchMedia && global.matchMedia('(prefers-color-scheme:dark)');
    if(mq && mq.addEventListener) mq.addEventListener('change',applyTheme);
    function visible(){ return shell.clientWidth>0 && shell.clientHeight>0; }
    var pendingFit=false;
    var ro=global.ResizeObserver?new ResizeObserver(function(){ if(!visible()) return; safeResize(); if(pendingFit){ pendingFit=false; recenter(true); } }):null; if(ro) ro.observe(shell);
    var healTimer=setInterval(function(){ if(visible()) heal(); },1500);   // filet de sécurité
    var etaTimer=setInterval(function(){ if(visible()) openPopups.forEach(refreshEta); },30000);   // temps d'arrivée mis à jour

    /* ----- Démarrage ----- */
    (opts.buses||(simulate?DEFAULT_BUSES:[])).forEach(addBus);
    updateCount(); buildFilters(); animate();

    /* ----- Événements ----- */
    function emit(n,d){ listeners.forEach(function(l){ if(l[0]===n) try{ l[1](d); }catch(e){ console.error(e); } }); }

    /* ----- API publique ----- */
    return {
      map: map,
      /** Met à jour (ou crée) un bus avec des données réelles (ex. Socket.IO).
       *  d = { no, lng, lat, state:'live'|'stale'|'off', line, driver, speed, nextStop } */
      updateBus: function(d){
        var b=byNo[String(d.no)] || addBus(d);
        if(d.heading!=null){ b._hdg=d.heading; b._fixedHdg=true; }
        if(d.lng!=null && d.lat!=null){ b.lngLat=[d.lng,d.lat]; b.marker.setLngLat(b.lngLat); trackHeading(b,b.lngLat); if(b._hdg==null){ var rh2=routeHeading(b); if(rh2!=null) b._hdg=rh2; } b.seen=Date.now(); if(!d.state && b.state==='stale') d.state='live'; }
        if(d.line!==undefined){ b.line=d.line!=null?(lineById[String(d.line)]||null):null; var hid=!!(b.line&&b.line._hidden); b._hidden=hid; b.el.style.display=hid?'none':''; }
        ['driver','nextStop'].forEach(function(k){ if(d[k]!=null) b[k]=d[k]; });
        if(d.speed!=null) b.spd=d.speed;
        if(d.state && d.state!==b.state){ b.state=d.state; }
        paintMarker(b); updateCount();
        if(b.popup){ b.popup.setLngLat(busPos(b)).setHTML(popupHtml(b)); }
        return b;
      },
      removeBus: function(no){ var b=byNo[String(no)]; if(!b) return; closePopup(b); b.marker.remove(); buses.splice(buses.indexOf(b),1); delete byNo[b.no]; updateCount(); },
      closeAllPopups: function(){ openPopups.slice().forEach(closePopup); },
      clearBuses: function(){ buses.slice().forEach(function(b){ closePopup(b); b.marker.remove(); }); buses=[]; byNo={}; updateCount(); },
      setStyle: setStyle,                       // 'dark-v11' | 'light-v11' | 'satellite-streets-v12' | 'outdoors-v12'
      setTheme: function(t){ opts.theme=t; applyTheme(); }, // 'auto' | 'light' | 'dark'
      /** Remplace toutes les lignes (et leurs arrêts) : [{ id, name, color, coords?, stops?:[{id,name,latitude,longitude,order}] }] */
      setLines: function(list,opt){
        normLines(list);
        buses.forEach(function(b){ if(b.line){ b.line=lineById[b.line.id]||null; } });
        drawRoutes();
        buildFilters(); updateCount();
        if(!opt||opt.recenter!==false) recenter(!map.loaded());   // pas d'animation tant que la carte charge
      },
      getLines: function(){ return LINES; },
      setStatus: setStatus,
      setBuses3D: setMode3d,                    // true / false : cars 3D sur la carte
      open3D: open3D,                           // ouvre la fenêtre « car en 3D » d'un bus (n°)                     // petit message au centre de la carte (null pour le masquer)
      setLineVisible: function(id,vis){ var L=lineById[id]; if(L){ setLineVisible(L,vis); buildFilters(); } },
      recenter: function(){ recenter(false); },
      fullscreen: toggleFull,
      focusBus: function(no){ var b=byNo[String(no)]; if(b){ flyToBus(b); openPopup(b); } },
      on: function(name,fn){ listeners.push([name,fn]); },   // 'busclick'
      destroy: function(){ cancelAnimationFrame(raf); clearInterval(healTimer); clearInterval(etaTimer); mo.disconnect(); if(ro) ro.disconnect(); if(mq && mq.removeEventListener) mq.removeEventListener('change',applyTheme);
        document.removeEventListener('click',closeMenu); document.removeEventListener('fullscreenchange',onFs); map.remove(); root.innerHTML=''; }
    };
  }

  global.UniBusCarte={ init:init, route:route, optimize:optimize, eta:eta, formatDuration:fmtDur, formatDistance:fmtKm, version:'1.3.0' };
})(window);
