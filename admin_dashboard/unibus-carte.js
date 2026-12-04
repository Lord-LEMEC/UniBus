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
  var DEFAULT_LINES=[
    {id:'L1',name:'Riviéra – Plateau',    colorVar:'--l1',coords:[[-3.9650,5.3405],[-3.9850,5.3460],[-4.0050,5.3440],[-4.0180,5.3300],[-4.0280,5.3205]]},
    {id:'L2',name:'Cocody – Technopole',  colorVar:'--l2',coords:[[-3.9760,5.3905],[-3.9850,5.3700],[-3.9950,5.3520],[-4.0080,5.3380],[-4.0200,5.3285]]},
    {id:'L3',name:'Centre – Adjamé',      colorVar:'--l3',coords:[[-3.9560,5.3450],[-3.9760,5.3350],[-3.9960,5.3300],[-4.0110,5.3360],[-4.0230,5.3460]]},
    {id:'L4',name:'Palmeraies – Riviéra', colorVar:'--l4',coords:[[-3.9500,5.3700],[-3.9700,5.3600],[-3.9900,5.3500],[-4.0080,5.3450],[-4.0250,5.3385]]}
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
        return L;
      });
      lineById={}; LINES.forEach(function(L){ lineById[L.id]=L; });
    }
    normLines(opts.lines||(simulate?DEFAULT_LINES:[]));
    function lineColor(L){ return L.color || (L.colorVar?cssv(L.colorVar):'') || cssv('--primary'); }
    function sid(L){ return 'ubcl-'+L.id; }
    function dist2(a,b){ var dx=(a[0]-b[0])*Math.cos(b[1]*Math.PI/180), dy=a[1]-b[1]; return dx*dx+dy*dy; }
    function nearestStop(b){ var L=b.line; if(!L||!L.stops.length) return null; var p=busPos(b), best=null, bd=Infinity;
      L.stops.forEach(function(s){ var d=dist2(p,[s.longitude,s.latitude]); if(d<bd){ bd=d; best=s; } }); return best; }
    function stopInfo(b){
      if(b.nextStop) return ['Prochain arrêt',b.nextStop];
      var s=nearestStop(b); if(s) return ['Arrêt le plus proche',s.name];
      var L=b.line; return ['Prochain arrêt', L?(L.name.split(' – ')[1]||L.name):'—'];
    }

    /* ----- Carte Mapbox ----- */
    mapboxgl.accessToken=opts.token;
    map=new mapboxgl.Map({ container:$('.ubc-map'), style:'mapbox://styles/mapbox/'+curStyle, center:opts.center||[-3.992,5.352], zoom:opts.zoom||11.4, attributionControl:true, trackResize:false });
    map.addControl(new mapboxgl.NavigationControl({showCompass:false}),'bottom-right');
    map.on('style.load',function(){ drawn=[]; drawRoutes(); });
    map.once('load',function(){ recenter(true); });

    function stopsGeoJSON(){
      var feats=[], seen={};
      LINES.forEach(function(L){ if(L._hidden) return; L.stops.forEach(function(s){
        var k=s.id||(s.longitude+','+s.latitude);
        if(seen[k]){ seen[k].properties.lines+=' · '+L.name; return; }
        var f={type:'Feature',properties:{name:s.name,lines:L.name,color:lineColor(L)},geometry:{type:'Point',coordinates:[s.longitude,s.latitude]}};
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
    map.on('click','ubc-stops',function(e){ var f=e.features&&e.features[0]; if(!f) return;
      new mapboxgl.Popup({offset:10,closeButton:true,maxWidth:'240px'}).setLngLat(f.geometry.coordinates)
        .setHTML('<div class="pp pp-stop"><span class="pp-k">Arrêt</span><b>'+esc(f.properties.name)+'</b><span class="pp-l">'+esc(f.properties.lines)+'</span></div>').addTo(map); });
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
      el.className='bus-marker'+(b.state==='off'?' off':'');
      el.innerHTML='<div class="bm-no" style="background:'+ring+'">'+esc(b.no)+'</div><div class="bm-circle" style="border-color:'+ring+'">'
        +'<svg viewBox="0 0 24 24" fill="none" stroke="'+col+'" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round">'+ICONS.bus+'</svg></div>';
    }
    function busPos(b){ return b.lngLat || (b.line&&b.line._cum?posAt(b.line,b.u):map.getCenter().toArray()); }
    function addBus(d){
      var L=d.line!=null?(lineById[String(d.line)]||null):null;
      var b={no:String(d.no), line:L, u:d.u!=null?d.u:Math.random(), state:d.state||'live', driver:d.driver||'—',
             spd:d.speed, nextStop:d.nextStop,
             sp:0.000018+Math.random()*0.000012, lngLat:d.lng!=null?[d.lng,d.lat]:null, seen:Date.now()};
      if(b.spd==null && simulate) b.spd=b.state==='off'?0:16+Math.floor(Math.random()*18);
      b.el=document.createElement('div'); paintMarker(b);
      b.el.addEventListener('click',function(ev){ ev.stopPropagation(); togglePopup(b); });
      b.marker=new mapboxgl.Marker({element:b.el}).setLngLat(busPos(b)).addTo(map);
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
      return '<div class="pp"><div class="pp-top"><div class="pp-no" style="background:'+lc+'">'+esc(b.no)+'</div><div><b>Bus '+esc(b.no)+'</b><span>'+esc(b.line?b.line.name:'Hors ligne')+'</span></div></div>'
        +'<div class="pp-grid"><div><span>Chauffeur</span><b>'+esc(b.driver)+'</b></div><div><span>Vitesse</span><b>'+(b.spd==null?'—':esc(Math.round(b.spd))+' km/h')+'</b></div>'
        +'<div><span>'+stopInfo(b)[0]+'</span><b>'+esc(stopInfo(b)[1])+'</b></div><div><span>Position</span><b style="color:var('+s[1]+')">'+s[0]+'</b></div></div></div>';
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
      emit('busclick',b);
      return true;
    }
    function togglePopup(b){ if(b.popup) closePopup(b); else openPopup(b); }

    /* ----- Animation (mode démo) ----- */
    function animate(){
      var last=performance.now();
      function frame(now){ var dt=Math.min(80,now-last); last=now;
        if(!visible()){ raf=requestAnimationFrame(frame); return; }   // carte cachée : on ne recalcule rien
        if(!RM) buses.forEach(function(b){ if(b.state==='off'||b._hidden||b.lngLat||!b.line||!b.line._cum) return; b.u=(b.u+b.sp*dt)%1; var ll=posAt(b.line,b.u); b.marker.setLngLat(ll); if(b.popup) b.popup.setLngLat(ll); });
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
        ch.innerHTML='<span style="width:10px;height:10px;border-radius:3px;background:'+lineColor(L)+';flex:0 0 auto"></span>'+esc(L.name)+'<span class="ck">'+ic('check')+'</span>';
        ch.addEventListener('click',function(e){ e.stopPropagation(); var off=ch.classList.toggle('chip-off'); ch.classList.toggle('on',!off); setLineVisible(L,!off); });
        mf.appendChild(ch);
      });
    }

    /* ----- Contrôles ----- */
    function allBounds(){ var b=new mapboxgl.LngLatBounds(); LINES.forEach(function(L){ L.coords.forEach(function(c){ b.extend(c); }); }); buses.forEach(function(x){ if(x.lngLat) b.extend(x.lngLat); }); return b; }
    function recenter(instant){ if(typeof visible==='function' && !visible()){ pendingFit=true; return; } try{ map.fitBounds(allBounds(),{padding:46,maxZoom:13,duration:instant?0:undefined}); }catch(e){} }
    function toggleFull(){ if(document.fullscreenElement){ document.exitFullscreen(); } else if(shell.requestFullscreen){ shell.requestFullscreen().then(function(){ setTimeout(function(){ map.resize(); },200); }).catch(function(){}); } }
    function setStyle(id){ curStyle=id; menu.querySelectorAll('.m-opt[data-s]').forEach(function(x){ x.classList.toggle('on',x.getAttribute('data-s')===id); }); map.setStyle('mapbox://styles/mapbox/'+id); }

    $('.m-layers').addEventListener('click',function(e){ e.stopPropagation(); menu.hidden=!menu.hidden; });
    menu.addEventListener('click',function(e){ e.stopPropagation(); var b=e.target.closest('.m-opt[data-s]'); if(b) setStyle(b.getAttribute('data-s')); });
    function closeMenu(){ if(!menu.hidden) menu.hidden=true; }
    document.addEventListener('click',closeMenu);
    var rb=root.querySelector('[data-act="recenter"]'), fb=root.querySelector('[data-act="full"]');
    if(rb) rb.addEventListener('click',function(){ recenter(false); });
    if(fb) fb.addEventListener('click',toggleFull);
    function onFs(){ setTimeout(function(){ map.resize(); },150); }
    document.addEventListener('fullscreenchange',onFs);
    var ms=$('.m-search input');
    ms.addEventListener('keydown',function(e){ if(e.key!=='Enter') return; var q=ms.value.replace(/\D/g,''); if(!q) return;
      var b=buses.filter(function(x){ return x.no.indexOf(q)>-1 && !x._hidden; })[0];
      if(b){ map.flyTo({center:busPos(b),zoom:14}); openPopup(b); } });

    /* Suivi du thème de la page hôte */
    var mo=new MutationObserver(applyTheme); mo.observe(document.documentElement,{attributes:true,attributeFilter:['data-theme']});
    var mq=global.matchMedia && global.matchMedia('(prefers-color-scheme:dark)');
    if(mq && mq.addEventListener) mq.addEventListener('change',applyTheme);
    function visible(){ return shell.clientWidth>0 && shell.clientHeight>0; }
    var pendingFit=false;
    var ro=global.ResizeObserver?new ResizeObserver(function(){ if(!visible()) return; map.resize(); if(pendingFit){ pendingFit=false; recenter(true); } }):null; if(ro) ro.observe(shell);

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
        if(d.lng!=null && d.lat!=null){ b.lngLat=[d.lng,d.lat]; b.marker.setLngLat(b.lngLat); b.seen=Date.now(); if(!d.state && b.state==='stale') d.state='live'; }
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
      setStatus: setStatus,                     // petit message au centre de la carte (null pour le masquer)
      setLineVisible: function(id,vis){ var L=lineById[id]; if(L){ setLineVisible(L,vis); buildFilters(); } },
      recenter: function(){ recenter(false); },
      fullscreen: toggleFull,
      focusBus: function(no){ var b=byNo[String(no)]; if(b){ map.flyTo({center:busPos(b),zoom:14}); openPopup(b); } },
      on: function(name,fn){ listeners.push([name,fn]); },   // 'busclick'
      destroy: function(){ cancelAnimationFrame(raf); mo.disconnect(); if(ro) ro.disconnect(); if(mq && mq.removeEventListener) mq.removeEventListener('change',applyTheme);
        document.removeEventListener('click',closeMenu); document.removeEventListener('fullscreenchange',onFs); map.remove(); root.innerHTML=''; }
    };
  }

  global.UniBusCarte={ init:init, version:'1.0.0' };
})(window);
