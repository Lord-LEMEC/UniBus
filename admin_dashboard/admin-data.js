/* =========================================================
   UniBus Admin — branchement sur l'API (NestJS)
   https://unibus-backend-dhhh.onrender.com/api/v1
   Contrats relevés dans le code du backend (branche main).
   Attention : le serveur limite à 60 requêtes / minute → on charge
   chaque section à l'ouverture, et les positions arrivent par Socket.IO.
   ========================================================= */
(function(){
  "use strict";
  var API=window.UniBusAPI, APP=window.UniBusApp;
  if(!API||!APP){ console.error('UniBus : index.html doit être chargé avant admin-data.js'); return; }
  var BACKEND=API.base.replace(/\/api\/v1\/?$/,'');
  var MAPBOX_TOKEN=window.UNIBUS_MAPBOX_TOKEN||'';
  var PALETTE=['#2563EB','#0D9488','#7C3AED','#D97706','#DB2777','#0891B2','#65A30D','#DC2626','#4F46E5','#CA8A04'];

  /* ---------- Outils ---------- */
  function $(s,ctx){ return (ctx||document).querySelector(s); }
  function esc(s){ return String(s==null?'':s).replace(/[&<>"']/g,function(c){ return {'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]; }); }
  function qs(o){ var p=[]; Object.keys(o||{}).forEach(function(k){ if(o[k]!==''&&o[k]!=null) p.push(encodeURIComponent(k)+'='+encodeURIComponent(o[k])); }); return p.length?'?'+p.join('&'):''; }
  function fmtNum(n){ return (n==null?'—':Number(n).toLocaleString('fr-FR')); }
  function fmtDT(d){ if(!d) return '—'; var x=new Date(d); return x.toLocaleDateString('fr-FR',{day:'2-digit',month:'short'})+' · '+x.toLocaleTimeString('fr-FR',{hour:'2-digit',minute:'2-digit'}); }
  function fmtD(d){ return d?new Date(d).toLocaleDateString('fr-FR',{day:'2-digit',month:'short',year:'numeric'}):'—'; }
  function ago(d){ var s=Math.max(0,(Date.now()-new Date(d).getTime())/1000); if(s<60) return "À l'instant"; if(s<3600) return 'Il y a '+Math.round(s/60)+' min'; if(s<86400) return 'Il y a '+Math.round(s/3600)+' h'; return 'Il y a '+Math.round(s/86400)+' j'; }
  function errMsg(r){
    if(!r) return 'Erreur inconnue.';
    if(r.status===0) return 'Serveur injoignable. Vérifie ta connexion (le serveur peut mettre ~1 min à se réveiller).';
    if(r.status===429) return 'Trop de requêtes : le serveur limite à 60 par minute. Patiente un instant.';
    var m=r.data&&r.data.message; if(Array.isArray(m)) m=m.join(' · ');
    if(m) return m;
    if(r.status===403) return "Action réservée à l'administrateur.";
    if(r.status===404) return 'Élément introuvable.';
    return 'Erreur du serveur ('+r.status+').';
  }
  function toast(t,m){ APP.toast(t,m); }
  function icons(ctx){ APP.renderIcons(ctx); }
  var cache={};
  function get(path,ttl){
    var c=cache[path]; if(c && Date.now()-c.t<(ttl||30000)) return Promise.resolve(c.r);
    return API.call(path).then(function(r){ if(r.ok) cache[path]={t:Date.now(),r:r}; return r; });
  }
  function invalidate(prefix){ Object.keys(cache).forEach(function(k){ if(k.indexOf(prefix)===0) delete cache[k]; }); }
  function send(method,path,body){ return API.call(path,{method:method,body:body}).then(function(r){ if(r.ok){ cache={}; } return r; }); }
  function loading(el,txt){ el.innerHTML='<div class="card loading-card">'+esc(txt||'Chargement…')+'</div>'; }
  function failed(el,r,retry){
    el.innerHTML='<div class="card err-card"><svg data-l="triangle-alert" style="width:18px;height:18px;color:var(--bad)"></svg><span>'+esc(errMsg(r))+'</span><button class="btn btn-ghost btn-sm">Réessayer</button></div>';
    icons(el); el.querySelector('button').onclick=retry;
  }
  function list(r){ return r&&r.data?(Array.isArray(r.data)?r.data:(r.data.items||[])):[]; }

  var L_BUS={ACTIVE:['Actif','ok'],INACTIVE:['Inactif','off'],MAINTENANCE:['Maintenance','warn']};
  var L_ROUTE={ACTIVE:['Active','ok'],INACTIVE:['Inactive','off']};
  var L_TRIP={SCHEDULED:['Programmé','info'],ACTIVE:['En cours','ok'],PAUSED:['En pause','warn'],COMPLETED:['Terminé','off'],CANCELLED:['Annulé','bad']};
  var L_INC={NEW:['Nouveau','bad'],IN_PROGRESS:['En cours','warn'],RESOLVED:['Résolu','ok']};
  var L_INC_TYPE={BREAKDOWN:'Panne',ACCIDENT:'Accident',DELAY:'Retard',TRAFFIC:'Embouteillage',OTHER:'Autre'};
  var L_ROLE={ADMIN:'Administrateur',DRIVER:'Chauffeur',STUDENT:'Étudiant'};
  var L_USER={ACTIVE:['Actif','ok'],DISABLED:['Désactivé','off']};
  function tag(map,v){ var x=map[v]||[v||'—','off']; return '<span class="tag '+x[1]+'">'+esc(x[0])+'</span>'; }
  function opts(map,cur,all){ return (all?'<option value="">'+all+'</option>':'')+Object.keys(map).map(function(k){ var lbl=Array.isArray(map[k])?map[k][0]:map[k]; return '<option value="'+k+'"'+(k===cur?' selected':'')+'>'+esc(lbl)+'</option>'; }).join(''); }

  /* ---------- Fenêtre de formulaire ---------- */
  function modal(o){
    var back=document.createElement('div'); back.className='mdl-back';
    back.innerHTML='<form class="mdl" novalidate><div class="mdl-h"><h3></h3><button type="button" aria-label="Fermer">×</button></div>'
      +'<div class="mdl-b">'+(o.hint?'<p class="hint">'+o.hint+'</p>':'')+'<div class="frm">'+(o.body||'')+'</div></div>'
      +'<div class="auth-err" hidden><svg data-l="triangle-alert"></svg><span></span></div>'
      +'<div class="mdl-f"><button type="button" class="btn btn-ghost" data-x>Annuler</button><button type="submit" class="btn '+(o.danger?'btn-danger':'btn-primary')+'">'+esc(o.submit||'Enregistrer')+'</button></div></form>';
    back.querySelector('h3').textContent=o.title; document.body.appendChild(back); icons(back);
    var form=back.querySelector('form'), err=back.querySelector('.auth-err'), btn=form.querySelector('[type=submit]');
    function close(){ back.remove(); document.removeEventListener('keydown',onKey); }
    function onKey(e){ if(e.key==='Escape') close(); }
    document.addEventListener('keydown',onKey);
    back.addEventListener('mousedown',function(e){ if(e.target===back) close(); });
    form.querySelector('.mdl-h button').onclick=close; form.querySelector('[data-x]').onclick=close;
    var first=form.querySelector('input,select,textarea'); if(first) setTimeout(function(){ first.focus(); },30);
    if(o.init) o.init(form);
    form.addEventListener('submit',function(e){ e.preventDefault(); err.hidden=true;
      var v={}; Array.prototype.forEach.call(form.elements,function(el){ if(el.name && !el.closest('[hidden]')) v[el.name]=el.type==='checkbox'?el.checked:el.value.trim(); });
      var bad=o.validate?o.validate(v,form):null; if(bad){ err.hidden=false; err.querySelector('span').textContent=bad; return; }
      btn.disabled=true; var lbl=btn.textContent; btn.textContent='Envoi…';
      Promise.resolve(o.onSubmit(v,form)).then(function(r){
        btn.disabled=false; btn.textContent=lbl;
        if(r && r.ok===false){ err.hidden=false; err.querySelector('span').textContent=errMsg(r); return; }
        close(); if(o.done) o.done(r);
      });
    });
    return back;
  }
  function confirmBox(title,text,label,fn,done){ modal({title:title,hint:text,submit:label,danger:true,onSubmit:fn,done:done}); }
  function fld(name,label,o){ o=o||{};
    if(o.select) return '<label class="'+(o.full?'full':'')+'"'+(o.hidden?' hidden':'')+' data-f="'+name+'">'+label+'<select name="'+name+'">'+o.select+'</select></label>';
    if(o.area) return '<label class="full">'+label+'<textarea name="'+name+'" maxlength="'+(o.max||500)+'">'+esc(o.value||'')+'</textarea></label>';
    return '<label class="'+(o.full?'full':'')+'"'+(o.hidden?' hidden':'')+' data-f="'+name+'">'+label+'<input name="'+name+'" type="'+(o.type||'text')+'"'+(o.step?' step="'+o.step+'"':'')+(o.min!=null?' min="'+o.min+'"':'')+(o.max?' maxlength="'+o.max+'"':'')+' value="'+esc(o.value==null?'':o.value)+'"'+(o.ph?' placeholder="'+esc(o.ph)+'"':'')+'></label>';
  }

  /* ---------- Squelette d'une section avec liste paginée ---------- */
  function section(view,title,sub,headBtns){
    var el=document.getElementById('view-'+view);
    el.innerHTML='<div class="view-head reveal"><div><h2>'+title+'</h2><p>'+sub+'</p></div><div style="margin-left:auto;display:flex;gap:9px;flex-wrap:wrap">'+(headBtns||'')+'</div></div><div class="sec-tabs"></div><div class="sec-bar"></div><div class="sec-body"></div>';
    icons(el); return el;
  }
  function searchBox(ph,val){ return '<label class="sec-search"><svg data-l="search"></svg><input type="search" placeholder="'+esc(ph)+'" value="'+esc(val||'')+'"></label>'; }
  function pager(r,page,go){
    var total=r.data.total||0, limit=r.data.limit||20, pages=Math.max(1,Math.ceil(total/limit));
    var d=document.createElement('div'); d.className='pager';
    d.innerHTML='<span>'+fmtNum(total)+' élément'+(total>1?'s':'')+' · page '+page+' / '+pages+'</span><button class="btn btn-ghost btn-sm" '+(page<=1?'disabled':'')+'>‹ Précédent</button><button class="btn btn-ghost btn-sm" '+(page>=pages?'disabled':'')+'>Suivant ›</button>';
    var b=d.querySelectorAll('button'); b[0].onclick=function(){ go(page-1); }; b[1].onclick=function(){ go(page+1); };
    return d;
  }
  function table(head,rows,empty){
    if(!rows.length) return '<div class="empty-card"><b>'+esc(empty[0])+'</b>'+esc(empty[1]||'')+'</div>';
    return '<div class="tbl-wrap"><table class="tbl"><thead><tr>'+head.map(function(h){ return '<th>'+h+'</th>'; }).join('')+'</tr></thead><tbody>'+rows.join('')+'</tbody></table></div>';
  }
  function debounce(fn,ms){ var t; return function(){ var a=arguments; clearTimeout(t); t=setTimeout(function(){ fn.apply(null,a); },ms); }; }

  /* =========================================================
     VUE D'ENSEMBLE — GET /admin/stats + GET /admin/audit-logs
     ========================================================= */
  var AUDIT={BUS_CREATED:'Bus créé',BUS_UPDATED:'Bus modifié',BUS_DISABLED:'Bus désactivé',ROUTE_CREATED:'Ligne créée',ROUTE_UPDATED:'Ligne modifiée',ROUTE_DISABLED:'Ligne désactivée',ROUTE_STOPS_SET:"Arrêts d'une ligne définis",
    STOP_CREATED:'Arrêt créé',STOP_UPDATED:'Arrêt modifié',STOP_DELETED:'Arrêt supprimé',TRIP_SCHEDULED:'Trajet programmé',TRIP_UPDATED:'Trajet modifié',TRIP_CANCELLED:'Trajet annulé',TRIP_STARTED:'Trajet démarré',TRIP_PAUSED:'Trajet en pause',TRIP_RESUMED:'Trajet repris',TRIP_ENDED:'Trajet terminé',TRIP_COMPLETED:'Trajet terminé',
    USER_CREATED:'Compte créé',USER_UPDATED:'Compte modifié',USER_DISABLED:'Compte désactivé',USER_ENABLED:'Compte réactivé',USER_PASSWORD_RESET:'Mot de passe réinitialisé',DRIVER_UPDATED:'Chauffeur modifié',
    ASSIGNMENT_CREATED:'Bus affecté à un chauffeur',ASSIGNMENT_UPDATED:'Affectation modifiée',INCIDENT_CREATED:'Incident signalé',INCIDENT_STATUS_CHANGED:"Statut d'incident modifié"};
  var AUDIT_IC=function(a){ return /INCIDENT/.test(a)?['triangle-alert','--stale']:/TRIP/.test(a)?['navigation','--primary-ink']:/BUS/.test(a)?['bus','--primary-ink']:/ROUTE|STOP/.test(a)?['route','--live']:['user-check','--live']; };
  function updateBadges(st){
    var bb=$('#badgeBus'), bi=$('#badgeInc'), dot=$('#bellDot');
    if(bb){ bb.hidden=!st.buses.total; bb.textContent=st.buses.total; }
    if(bi){ bi.hidden=!st.incidents.open; bi.textContent=st.incidents.open; }
    if(dot){ dot.hidden=!st.incidents.open; }
    var bell=$('#bellBtn'); if(bell) bell.title=st.incidents.open?st.incidents.open+' incident(s) à traiter':'Aucun incident ouvert';
  }
  function loadDashboard(){
    var body=$('#dashBody'); if(!body) return;
    if(!body.dataset.loaded) loading(body,'Chargement des données du serveur… (jusqu’à 1 min si le serveur se réveille)');
    get('/admin/stats',15000).then(function(r){
      if(!r.ok){ failed(body,r,loadDashboard); return; }
      var st=r.data; body.dataset.loaded='1'; updateBadges(st);
      var maxDay=Math.max.apply(null,st.tripsPerDay.map(function(d){ return d.count; }).concat([1]));
      var kpi=function(ic,l,v,s){ return '<div class="kpi-row"><div class="ki"><svg data-l="'+ic+'"></svg></div><span>'+l+'</span><b class="tnum">'+fmtNum(v)+'</b>'+(s?'<small>'+s+'</small>':'')+'</div>'; };
      body.innerHTML='<div class="grid">'
        +'<article class="card stat reveal"><div class="top"><div class="ic" style="background:var(--primary-soft);color:var(--primary-ink)"><svg data-l="bus"></svg></div><span class="pill live">'+fmtNum(st.buses.active)+(st.buses.active>1?' actifs':' actif')+'</span></div><div class="lbl">Bus en circulation</div><div class="val tnum">'+fmtNum(st.buses.inService)+' <span style="font-size:15px;color:var(--faint)">/ '+fmtNum(st.buses.total)+'</span></div></article>'
        +'<article class="card stat reveal"><div class="top"><div class="ic" style="background:var(--live-soft);color:var(--live)"><svg data-l="users"></svg></div></div><div class="lbl">Étudiants (comptes actifs)</div><div class="val tnum">'+fmtNum(st.users.students)+'</div></article>'
        +'<article class="card stat reveal"><div class="top"><div class="ic" style="background:var(--stale-soft);color:var(--stale)"><svg data-l="id-card"></svg></div></div><div class="lbl">Chauffeurs (comptes actifs)</div><div class="val tnum">'+fmtNum(st.users.drivers)+'</div></article>'
        +'<article class="card stat reveal"><div class="top"><div class="ic" style="background:var(--bad-soft);color:var(--bad)"><svg data-l="triangle-alert"></svg></div>'+(st.incidents.open?'<span class="pill stale">À traiter</span>':'')+'</div><div class="lbl">Incidents ouverts</div><div class="val tnum">'+fmtNum(st.incidents.open)+'</div></article>'
        +'<section class="card reveal" style="grid-column:span 4"><div class="p-head"><div><h3>Réseau</h3><p>Mis à jour '+ago(st.generatedAt).toLowerCase()+'</p></div></div><div style="padding:0 18px 12px">'
          +kpi('bus','Bus (total)',st.buses.total,fmtNum(st.buses.maintenance)+' en maintenance')+kpi('route','Lignes actives',st.routes.active,'/ '+fmtNum(st.routes.total))+kpi('map-pin','Arrêts',st.stops)
          +kpi('navigation','Trajets en cours',st.trips.inProgress)+kpi('calendar','Trajets programmés',st.trips.scheduled)+kpi('user-check','Administrateurs',st.users.admins)+'</div></section>'
        +'<section class="card reveal" style="grid-column:span 4"><div class="p-head"><div><h3>Trajets — 7 derniers jours</h3><p>Hors trajets annulés</p></div></div><div class="bars">'
          +st.tripsPerDay.map(function(d){ var dt=new Date(d.day+'T12:00:00Z'); return '<div class="bar"><b>'+d.count+'</b><i style="height:'+Math.max(2,Math.round(d.count/maxDay*100))+'%"></i><span>'+dt.toLocaleDateString('fr-FR',{weekday:'short'})+'</span></div>'; }).join('')+'</div></section>'
        +'<section class="card reveal" style="grid-column:span 4"><div class="p-head"><div><h3>Activité récente</h3><p>Journal d’audit</p></div></div><div class="tl" id="timeline"><div class="muted" style="font-size:12.5px;color:var(--faint)">Chargement…</div></div></section>'
        +'</div>';
      icons(body);
      get('/admin/audit-logs?limit=6',30000).then(function(a){
        var tl=$('#timeline'); if(!tl) return;
        if(!a.ok){ tl.innerHTML='<p style="font-size:12.5px;color:var(--faint)">'+esc(errMsg(a))+'</p>'; return; }
        var items=list(a); if(!items.length){ tl.innerHTML='<p style="font-size:12.5px;color:var(--faint)">Aucune action enregistrée pour le moment.</p>'; return; }
        tl.innerHTML=items.map(function(x){ var ic=AUDIT_IC(x.action); return '<div class="tl-item"><div class="tl-ic" style="background:color-mix(in srgb,var('+ic[1]+') 15%,transparent);color:var('+ic[1]+')"><svg data-l="'+ic[0]+'"></svg></div><div class="tl-body"><p><b>'+esc(AUDIT[x.action]||x.action)+'</b>'+(x.user?' · '+esc(x.user.name):'')+'</p><time>'+ago(x.createdAt)+'</time></div></div>'; }).join('');
        icons(tl);
      });
    });
  }

  /* =========================================================
     SUPERVISION — carte : /routes + /routes/:id/stops + /buses
     + /admin/trips (chauffeurs) + /tracking/buses + Socket.IO
     ========================================================= */
  var carte=null, socket=null, busById={}, driverByBus={}, pollTimer=0, mapLoaded=0;
  function ensureMap(){
    if(carte) return;
    if(!window.UniBusCarte||!window.mapboxgl){ $('#mapHost').innerHTML='<div class="card err-card">La bibliothèque de carte n’a pas pu être chargée.</div>'; return; }
    carte=UniBusCarte.init('#mapHost',{ token:MAPBOX_TOKEN, simulate:false, theme:'auto', routing:true });
    carte.setStatus('Chargement des lignes et des bus…');
  }
  function loadMapData(force){
    if(!carte) return;
    if(!force && Date.now()-mapLoaded<60000) return;
    mapLoaded=Date.now();
    Promise.all([ get('/routes'+qs({limit:100}),120000), get('/buses'+qs({limit:100}),60000) ]).then(function(rr){
      var routesR=rr[0], busesR=rr[1];
      if(!routesR.ok){ carte.setStatus(errMsg(routesR)); mapLoaded=0; return; }
      busById={}; list(busesR).forEach(function(b){ busById[b.id]=b; });
      var routes=list(routesR).filter(function(x){ return x.status==='ACTIVE'; });
      if(!routes.length){ carte.setLines([]); carte.setStatus('Aucune ligne active enregistrée sur le serveur.'); refreshPositions(); return; }
      Promise.all(routes.map(function(rt){ return get('/routes/'+rt.id+'/stops',120000); })).then(function(stopsR){
        var lines=routes.map(function(rt,i){ var st=stopsR[i].ok?list(stopsR[i]):[];
          return { id:rt.id, name:rt.name, color:PALETTE[i%PALETTE.length],
                   stops:st.map(function(s){ return { id:s.id, name:s.name, latitude:s.latitude, longitude:s.longitude, order:s.stopOrder }; }) }; });
        carte.setLines(lines); carte.setStatus(null); refreshPositions(); connectSocket();
      });
    });
    // chauffeurs des trajets en cours (pour la fiche bus)
    Promise.all([ get('/admin/trips'+qs({status:'ACTIVE',limit:100}),30000), get('/admin/trips'+qs({status:'PAUSED',limit:100}),30000) ]).then(function(tt){
      driverByBus={}; tt.forEach(function(t){ list(t).forEach(function(x){ if(x.bus&&x.driver&&x.driver.user) driverByBus[x.bus.id]=x.driver.user.name; }); });
    });
  }
  function busLabel(busId){ var b=busById[busId]; return b?b.busNumber:String(busId).slice(0,4); }
  function applyPosition(p){
    if(!carte||!p||p.latitude==null) return;
    carte.updateBus({ no:busLabel(p.busId), lng:p.longitude, lat:p.latitude, line:p.routeId, speed:p.speed, heading:p.heading,
      driver:driverByBus[p.busId]||'—', state:p.isStale?'stale':'live' });
  }
  function refreshPositions(){
    if(!carte) return;
    API.call('/tracking/buses').then(function(r){
      if(!r.ok){ carte.setStatus(errMsg(r)); return; }
      var ps=list(r); ps.forEach(applyPosition);
      carte.setStatus(ps.length?null:'Aucun bus en circulation pour le moment.');
    });
  }
  function connectSocket(){
    if(socket||!window.io) { if(!window.io) startPolling(); return; }
    var s=null; try{ s=JSON.parse(sessionStorage.getItem('unibus-session')); }catch(e){}
    if(!s) return;
    socket=io(BACKEND,{ auth:{ token:s.accessToken }, transports:['websocket','polling'], reconnectionDelayMax:15000 });
    socket.on('connect',function(){ stopPolling(); });
    socket.on('connect_error',function(){ startPolling(); });
    socket.on('disconnect',function(){ startPolling(); });
    socket.on('bus:location',applyPosition);
    socket.on('trip:status',function(e){
      if(!carte||!e) return;
      if(e.status==='COMPLETED'||e.status==='CANCELLED'){ carte.removeBus(busLabel(e.busId)); }
      else { invalidate('/admin/trips'); }
      toast('Trajet '+(L_TRIP[e.status]?L_TRIP[e.status][0].toLowerCase():e.status),'Bus '+busLabel(e.busId));
    });
    socket.on('incident:created',function(inc){ invalidate('/admin/stats'); invalidate('/incidents'); toast('Nouvel incident',(L_INC_TYPE[inc&&inc.type]||'')+(inc&&inc.bus?' · Bus '+inc.bus.busNumber:'')); get('/admin/stats',0).then(function(r){ if(r.ok) updateBadges(r.data); }); if(APP.current()==='incidents') loadIncidents(); });
    socket.on('incident:updated',function(){ invalidate('/incidents'); });
    socket.on('auth:expired',function(){
      // le jeton d'accès a expiré : on le renouvelle (via /auth/me) puis on se reconnecte
      socket.disconnect(); API.call('/auth/me').then(function(){ var ns=null; try{ ns=JSON.parse(sessionStorage.getItem('unibus-session')); }catch(e){} if(ns){ socket.auth={token:ns.accessToken}; socket.connect(); } });
    });
  }
  function startPolling(){ if(pollTimer) return; pollTimer=setInterval(function(){ if(APP.current()==='supervision' && document.visibilityState!=='hidden') refreshPositions(); },30000); }
  function stopPolling(){ clearInterval(pollTimer); pollTimer=0; }
  function disconnectAll(){ stopPolling(); if(socket){ socket.disconnect(); socket=null; } if(carte){ try{ carte.destroy(); }catch(e){} carte=null; } mapLoaded=0; cache={}; }

  /* =========================================================
     BUS — GET /buses · POST/PATCH/DELETE /admin/buses
     ========================================================= */
  var busState={page:1,search:'',status:''};
  function busForm(b){
    b=b||{};
    modal({ title:b.id?'Modifier le bus '+b.busNumber:'Ajouter un bus',
      body:fld('busNumber','Numéro du bus',{value:b.busNumber,max:30,ph:'Ex. : 07'})+fld('registrationNumber','Immatriculation',{value:b.registrationNumber,max:30,ph:'Ex. : 1234 AB 01'})
        +fld('capacity','Capacité (places)',{type:'number',min:1,value:b.capacity||45})+fld('status','Statut',{select:opts(L_BUS,b.status||'ACTIVE')})
        +fld('description','Description',{area:true,value:b.description}),
      validate:function(v){ if(!v.busNumber||!v.registrationNumber) return 'Numéro et immatriculation obligatoires.'; var c=+v.capacity; if(!(c>=1&&c<=200)) return 'La capacité doit être entre 1 et 200.'; },
      onSubmit:function(v){ var body={busNumber:v.busNumber,registrationNumber:v.registrationNumber,capacity:+v.capacity,status:v.status}; if(v.description) body.description=v.description;
        return b.id?send('PATCH','/admin/buses/'+b.id,body):send('POST','/admin/buses',body); },
      done:function(){ toast(b.id?'Bus modifié':'Bus ajouté',v_bn(b)); loadBus(); } });
  }
  function v_bn(b){ return b&&b.busNumber?'Bus '+b.busNumber:''; }
  function loadBus(){
    var el=document.getElementById('view-bus');
    if(!el.dataset.built){ el.dataset.built='1';
      section('bus','Bus','Flotte enregistrée sur le serveur (§5.2)','<button class="btn btn-primary" id="busAdd"><svg data-l="plus"></svg><span>Ajouter un bus</span></button>');
      var bar=$('.sec-bar',el); bar.innerHTML=searchBox('Rechercher un numéro ou une immatriculation…',busState.search)+'<select class="sel">'+opts(L_BUS,busState.status,'Tous les statuts')+'</select>'; icons(el);
      $('input',bar).addEventListener('input',debounce(function(e){ busState.search=e.target.value.trim(); busState.page=1; loadBus(); },400));
      $('select',bar).onchange=function(e){ busState.status=e.target.value; busState.page=1; loadBus(); };
      $('#busAdd').onclick=function(){ busForm(); };
    }
    var body=$('.sec-body',el); loading(body);
    get('/buses'+qs({page:busState.page,limit:20,search:busState.search,status:busState.status}),15000).then(function(r){
      if(!r.ok){ failed(body,r,loadBus); return; }
      var items=list(r);
      body.innerHTML='<div class="card">'+table(['N°','Immatriculation','Capacité','Statut','Description',''],items.map(function(b,i){
        return '<tr><td><span class="num-badge">'+esc(b.busNumber)+'</span></td><td class="strong">'+esc(b.registrationNumber)+'</td><td>'+esc(b.capacity)+' places</td><td>'+tag(L_BUS,b.status)+'</td><td class="muted">'+esc(b.description||'—')+'</td>'
          +'<td class="acts-cell"><div class="acts"><button class="btn btn-ghost btn-sm" data-a="edit" data-i="'+i+'">Modifier</button>'
          +(b.status!=='INACTIVE'?'<button class="btn btn-danger btn-sm" data-a="off" data-i="'+i+'">Désactiver</button>':'<button class="btn btn-ghost btn-sm" data-a="on" data-i="'+i+'">Réactiver</button>')+'</div></td></tr>'; }),
        ['Aucun bus',busState.search||busState.status?'Aucun bus ne correspond à la recherche.':'Ajoute le premier bus avec le bouton « Ajouter un bus ».'])+'</div>';
      if(items.length) $('.card',body).appendChild(pager(r,busState.page,function(p){ busState.page=p; loadBus(); }));
      body.onclick=function(e){ var t=e.target.closest('[data-a]'); if(!t) return; var b=items[+t.dataset.i];
        if(t.dataset.a==='edit') busForm(b);
        if(t.dataset.a==='off') confirmBox('Désactiver le bus '+b.busNumber,'Le bus passe en « Inactif » (il n’est pas supprimé : son historique est conservé). Il ne pourra plus être affecté à un trajet.','Désactiver',function(){ return send('DELETE','/admin/buses/'+b.id); },function(){ toast('Bus désactivé','Bus '+b.busNumber); loadBus(); });
        if(t.dataset.a==='on') send('PATCH','/admin/buses/'+b.id,{status:'ACTIVE'}).then(function(x){ if(x.ok){ toast('Bus réactivé','Bus '+b.busNumber); loadBus(); } else toast('Erreur',errMsg(x)); });
      };
    });
  }

  /* =========================================================
     CHAUFFEURS & ÉTUDIANTS — /admin/drivers · /admin/users · /admin/assignments
     ========================================================= */
  var pState={tab:'DRIVER',page:1,search:''};
  function userForm(role){
    modal({ title:'Créer un compte', hint:'Le compte est créé directement sur le serveur. Communique le mot de passe provisoire à la personne : elle pourra le changer ensuite.',
      body:fld('role','Rôle',{select:opts(L_ROLE,role||'DRIVER'),full:true})+fld('name','Nom complet',{max:100,full:true})+fld('email','E-mail',{type:'email',max:255})+fld('password','Mot de passe provisoire',{type:'text',ph:'8 caractères minimum'})
        +fld('licenseNumber','N° de permis',{max:50})+fld('studentNumber','N° étudiant',{max:50,hidden:true})+fld('phone','Téléphone',{max:30}),
      init:function(f){ var sel=f.elements.role; function sync(){ f.querySelector('[data-f=licenseNumber]').hidden=sel.value!=='DRIVER'; f.querySelector('[data-f=studentNumber]').hidden=sel.value!=='STUDENT'; } sel.onchange=sync; sync(); },
      validate:function(v){ if(!v.name) return 'Le nom est obligatoire.'; if(!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(v.email)) return 'E-mail invalide.'; if((v.password||'').length<8) return 'Le mot de passe doit faire au moins 8 caractères.';
        if(v.role==='DRIVER'&&!v.licenseNumber) return 'Le numéro de permis est obligatoire pour un chauffeur.'; if(v.role==='STUDENT'&&!v.studentNumber) return 'Le numéro étudiant est obligatoire pour un étudiant.'; },
      onSubmit:function(v){ var body={name:v.name,email:v.email,password:v.password,role:v.role}; if(v.role==='DRIVER') body.licenseNumber=v.licenseNumber; if(v.role==='STUDENT') body.studentNumber=v.studentNumber; if(v.phone) body.phone=v.phone; return send('POST','/admin/users',body); },
      done:function(r){ toast('Compte créé',(r.data&&r.data.name)||''); pState.tab=r.data&&r.data.role||pState.tab; pState.page=1; loadPersonnes(true); } });
  }
  function resetPwd(u){
    modal({ title:'Réinitialiser le mot de passe', hint:'Nouveau mot de passe pour <b>'+esc(u.name)+'</b>. Toutes ses sessions seront fermées.', body:fld('newPassword','Nouveau mot de passe',{full:true,ph:'8 caractères minimum'}),
      validate:function(v){ if((v.newPassword||'').length<8) return 'Au moins 8 caractères.'; }, onSubmit:function(v){ return send('POST','/admin/users/'+u.id+'/reset-password',{newPassword:v.newPassword}); },
      done:function(){ toast('Mot de passe réinitialisé',u.name); } });
  }
  function toggleUser(u,reload){
    var off=u.status==='ACTIVE';
    if(off) confirmBox('Désactiver le compte','<b>'+esc(u.name)+'</b> ne pourra plus se connecter et ses sessions seront fermées.','Désactiver',function(){ return send('PATCH','/admin/users/'+u.id,{status:'DISABLED'}); },function(){ toast('Compte désactivé',u.name); reload(); });
    else send('PATCH','/admin/users/'+u.id,{status:'ACTIVE'}).then(function(x){ if(x.ok){ toast('Compte réactivé',u.name); reload(); } else toast('Erreur',errMsg(x)); });
  }
  function assignForm(d){
    get('/buses'+qs({status:'ACTIVE',limit:100}),30000).then(function(r){
      var buses=list(r); if(!buses.length){ toast('Aucun bus actif','Ajoute ou réactive un bus d’abord.'); return; }
      var now=new Date(Date.now()-new Date().getTimezoneOffset()*60000).toISOString().slice(0,16);
      modal({ title:'Affecter un bus à '+d.user.name, hint:'Un chauffeur ne peut conduire que le bus qui lui est affecté. Laisse la date de fin vide pour une affectation sans fin.',
        body:fld('busId','Bus',{select:buses.map(function(b){ return '<option value="'+b.id+'">Bus '+esc(b.busNumber)+' · '+esc(b.registrationNumber)+'</option>'; }).join(''),full:true})
          +fld('startDate','Début',{type:'datetime-local',value:now})+fld('endDate','Fin (facultatif)',{type:'datetime-local'}),
        validate:function(v){ if(!v.startDate) return 'La date de début est obligatoire.'; if(v.endDate && new Date(v.endDate)<=new Date(v.startDate)) return 'La fin doit être après le début.'; },
        onSubmit:function(v){ var body={driverId:d.id,busId:v.busId,startDate:new Date(v.startDate).toISOString()}; if(v.endDate) body.endDate=new Date(v.endDate).toISOString(); return send('POST','/admin/assignments',body); },
        done:function(){ toast('Bus affecté',d.user.name); loadPersonnes(); } });
    });
  }
  function loadPersonnes(rebuildTabs){
    var el=document.getElementById('view-personnes');
    if(!el.dataset.built){ el.dataset.built='1';
      section('personnes','Chauffeurs & étudiants','Comptes et affectations (§5.3)','<button class="btn btn-primary" id="userAdd"><svg data-l="plus"></svg><span>Créer un compte</span></button>');
      var bar=$('.sec-bar',el); bar.innerHTML=searchBox('Rechercher un nom ou un e-mail…'); icons(el);
      $('input',bar).addEventListener('input',debounce(function(e){ pState.search=e.target.value.trim(); pState.page=1; loadPersonnes(); },400));
      $('#userAdd').onclick=function(){ userForm(pState.tab); };
    }
    var tabs=$('.sec-tabs',el);
    tabs.innerHTML='<div class="tabs">'+[['DRIVER','Chauffeurs'],['STUDENT','Étudiants'],['ADMIN','Administrateurs']].map(function(t){ return '<button class="tab'+(pState.tab===t[0]?' on':'')+'" data-t="'+t[0]+'">'+t[1]+'</button>'; }).join('')+'</div>';
    tabs.onclick=function(e){ var t=e.target.closest('[data-t]'); if(!t) return; pState.tab=t.dataset.t; pState.page=1; loadPersonnes(); };
    var body=$('.sec-body',el); loading(body);
    var reload=function(){ loadPersonnes(); };
    if(pState.tab==='DRIVER'){
      get('/admin/drivers'+qs({page:pState.page,limit:20,search:pState.search}),15000).then(function(r){
        if(!r.ok){ failed(body,r,reload); return; }
        var items=list(r);
        body.innerHTML='<div class="card">'+table(['Chauffeur','N° de permis','Téléphone','Bus affecté','Compte',''],items.map(function(d,i){
          var a=d.currentAssignment;
          return '<tr><td><div class="strong">'+esc(d.user.name)+'</div><div class="muted">'+esc(d.user.email)+'</div></td><td>'+esc(d.licenseNumber)+'</td><td>'+esc(d.phone||'—')+'</td>'
            +'<td>'+(a?'<span class="num-badge">'+esc(a.bus.busNumber)+'</span>'+(a.endDate?' <span class="muted">jusqu’au '+fmtD(a.endDate)+'</span>':''):'<span class="muted">Aucun</span>')+'</td><td>'+tag(L_USER,d.user.status)+'</td>'
            +'<td class="acts-cell"><div class="acts"><button class="btn btn-ghost btn-sm" data-a="assign" data-i="'+i+'">Affecter un bus</button><button class="btn btn-ghost btn-sm" data-a="pwd" data-i="'+i+'">Mot de passe</button>'
            +'<button class="btn '+(d.user.status==='ACTIVE'?'btn-danger':'btn-ghost')+' btn-sm" data-a="toggle" data-i="'+i+'">'+(d.user.status==='ACTIVE'?'Désactiver':'Réactiver')+'</button></div></td></tr>'; }),
          ['Aucun chauffeur','Crée un compte avec le rôle « Chauffeur ».'])+'</div>';
        if(items.length) $('.card',body).appendChild(pager(r,pState.page,function(p){ pState.page=p; reload(); }));
        body.onclick=function(e){ var t=e.target.closest('[data-a]'); if(!t) return; var d=items[+t.dataset.i];
          if(t.dataset.a==='assign') assignForm(d); if(t.dataset.a==='pwd') resetPwd(d.user); if(t.dataset.a==='toggle') toggleUser(d.user,reload); };
      });
    } else {
      get('/admin/users'+qs({role:pState.tab,page:pState.page,limit:20,search:pState.search}),15000).then(function(r){
        if(!r.ok){ failed(body,r,reload); return; }
        var items=list(r), stu=pState.tab==='STUDENT';
        body.innerHTML='<div class="card">'+table(['Nom',stu?'N° étudiant':'E-mail',stu?'Téléphone':'Créé le','Compte',''],items.map(function(u,i){
          return '<tr><td><div class="strong">'+esc(u.name)+'</div>'+(stu?'<div class="muted">'+esc(u.email)+'</div>':'')+'</td><td>'+esc(stu?(u.student&&u.student.studentNumber||'—'):u.email)+'</td><td>'+esc(stu?(u.student&&u.student.phone||'—'):fmtD(u.createdAt))+'</td><td>'+tag(L_USER,u.status)+'</td>'
            +'<td class="acts-cell"><div class="acts"><button class="btn btn-ghost btn-sm" data-a="pwd" data-i="'+i+'">Mot de passe</button><button class="btn '+(u.status==='ACTIVE'?'btn-danger':'btn-ghost')+' btn-sm" data-a="toggle" data-i="'+i+'">'+(u.status==='ACTIVE'?'Désactiver':'Réactiver')+'</button></div></td></tr>'; }),
          [stu?'Aucun étudiant':'Aucun administrateur',stu?'Les étudiants s’inscrivent depuis l’application mobile.':''])+'</div>';
        if(items.length) $('.card',body).appendChild(pager(r,pState.page,function(p){ pState.page=p; reload(); }));
        body.onclick=function(e){ var t=e.target.closest('[data-a]'); if(!t) return; var u=items[+t.dataset.i];
          if(t.dataset.a==='pwd') resetPwd(u); if(t.dataset.a==='toggle') toggleUser(u,reload); };
      });
    }
  }

  /* =========================================================
     LIGNES & ARRÊTS — /routes · /stops · /admin/routes · /admin/stops
     ========================================================= */
  var lState={tab:'routes',page:1,search:''};
  function routeForm(rt){
    rt=rt||{};
    modal({ title:rt.id?'Modifier la ligne':'Nouvelle ligne', hint:rt.id?'':'Après la création, utilise « Arrêts » pour définir les arrêts dans l’ordre : le tracé de la ligne est calculé à partir d’eux (2 arrêts minimum).',
      body:fld('name','Nom de la ligne',{full:true,max:100,value:rt.name,ph:'Ex. : Riviéra – Plateau'})+fld('startPoint','Départ',{max:100,value:rt.startPoint})+fld('endPoint','Arrivée',{max:100,value:rt.endPoint})+fld('status','Statut',{select:opts(L_ROUTE,rt.status||'ACTIVE')}),
      validate:function(v){ if(!v.name||!v.startPoint||!v.endPoint) return 'Nom, départ et arrivée sont obligatoires.'; },
      onSubmit:function(v){ return rt.id?send('PATCH','/admin/routes/'+rt.id,v):send('POST','/admin/routes',v); },
      done:function(){ toast(rt.id?'Ligne modifiée':'Ligne créée',''); mapLoaded=0; loadLignes(); } });
  }
  function stopForm(s){
    s=s||{};
    modal({ title:s.id?'Modifier l’arrêt':'Nouvel arrêt', hint:'Astuce : dans Google Maps, un clic droit sur un lieu affiche ses coordonnées (latitude, longitude).',
      body:fld('name','Nom de l’arrêt',{full:true,max:100,value:s.name,ph:'Ex. : Université FHB'})+fld('latitude','Latitude',{type:'number',step:'any',value:s.latitude,ph:'5.3456'})+fld('longitude','Longitude',{type:'number',step:'any',value:s.longitude,ph:'-3.9876'})+fld('description','Description',{area:true,value:s.description}),
      validate:function(v){ var la=parseFloat(v.latitude), lo=parseFloat(v.longitude); if(!v.name) return 'Le nom est obligatoire.'; if(!(la>=-90&&la<=90)||!(lo>=-180&&lo<=180)||isNaN(la)||isNaN(lo)) return 'Latitude (−90 à 90) et longitude (−180 à 180) invalides.'; },
      onSubmit:function(v){ var body={name:v.name,latitude:parseFloat(v.latitude),longitude:parseFloat(v.longitude)}; if(v.description) body.description=v.description; return s.id?send('PATCH','/admin/stops/'+s.id,body):send('POST','/admin/stops',body); },
      done:function(){ toast(s.id?'Arrêt modifié':'Arrêt créé',''); mapLoaded=0; loadLignes(); } });
  }
  function routeStopsForm(rt){
    Promise.all([ get('/stops'+qs({limit:100}),30000), get('/routes/'+rt.id+'/stops',0) ]).then(function(rr){
      if(!rr[0].ok){ toast('Erreur',errMsg(rr[0])); return; }
      var all=list(rr[0]), order=list(rr[1]).map(function(s){ return s.id; });
      if(all.length<2){ toast('Pas assez d’arrêts','Crée au moins 2 arrêts dans l’onglet « Arrêts ».'); return; }
      modal({ title:'Arrêts de « '+rt.name+' »', hint:'Clique sur les arrêts <b>dans l’ordre de passage</b> (2 minimum). Re-clique pour retirer un arrêt.',
        body:'<div class="full pick-list"></div><div class="full route-sum"><span class="rs-txt"></span><button type="button" class="btn btn-ghost btn-sm" data-opt>Optimiser l’ordre</button></div>', submit:'Enregistrer l’ordre',
        init:function(f){ var box=f.querySelector('.pick-list'), sum=f.querySelector('.rs-txt'), ob=f.querySelector('[data-opt]'), seqN=0;
          var byId={}; all.forEach(function(s){ byId[s.id]=s; });
          function pts(ids){ return ids.map(function(id){ return [+byId[id].longitude,+byId[id].latitude]; }); }
          function draw(){ box.innerHTML=all.map(function(s){ var n=order.indexOf(s.id); return '<div class="pick'+(n>-1?' on':'')+'" data-id="'+s.id+'"><span class="ord">'+(n>-1?n+1:'')+'</span>'+esc(s.name)+'<span class="muted">'+(+s.latitude).toFixed(4)+', '+(+s.longitude).toFixed(4)+'</span></div>'; }).join(''); summary(); }
          // Distance et durée du trajet routier dans l’ordre choisi (Mapbox Directions)
          var summary=debounce(function(extra){
            var my=++seqN; ob.disabled=order.length<3||order.length>12; ob.title=order.length>12?'12 arrêts maximum pour l’optimisation':(order.length<3?'Choisis au moins 3 arrêts':'Garde le premier et le dernier arrêt, réordonne ceux du milieu');
            if(order.length<2){ sum.textContent='Choisis au moins 2 arrêts pour voir le trajet.'; return; }
            if(order.length>25){ sum.textContent='Plus de 25 arrêts : trajet non calculé.'; return; }
            sum.textContent='Calcul du trajet…';
            UniBusCarte.route(pts(order),MAPBOX_TOKEN).then(function(r){ if(my!==seqN) return; sum.innerHTML='Trajet par la route : <b>'+UniBusCarte.formatDistance(r.distance)+' · ~'+UniBusCarte.formatDuration(r.duration)+'</b> <span class="muted">(sans trafic)</span>'+(extra||''); })
              .catch(function(){ if(my===seqN) sum.textContent='Trajet routier indisponible pour le moment.'; });
          },350);
          box.onclick=function(e){ var p=e.target.closest('.pick'); if(!p) return; var id=p.dataset.id, n=order.indexOf(id); if(n>-1) order.splice(n,1); else order.push(id); draw(); };
          // Meilleur ordre : départ et arrivée fixes, arrêts du milieu réordonnés (Mapbox Optimization)
          ob.onclick=function(){
            if(order.length<3) return; ob.disabled=true; ob.textContent='Optimisation…';
            var before=null;
            UniBusCarte.route(pts(order),MAPBOX_TOKEN).then(function(r){ before=r.duration; },function(){})
              .then(function(){ return UniBusCarte.optimize(pts(order),MAPBOX_TOKEN); })
              .then(function(res){
                var old=order.slice(); order=res.order.map(function(i){ return old[i]; });
                var gain=before!=null?Math.round((before-res.duration)/60):null, same=old.join()===order.join();
                ob.textContent='Optimiser l’ordre'; draw();
                summary(same?' · <span class="tag ok">déjà l’ordre le plus rapide</span>':(gain>0?' · <span class="tag ok">~'+gain+' min gagnées</span>':' · <span class="tag info">ordre optimisé</span>'));
              })
              .catch(function(e){ ob.textContent='Optimiser l’ordre'; ob.disabled=false; toast('Optimisation impossible',e.message||''); });
          };
          draw(); },
        validate:function(){ if(order.length<2) return 'Choisis au moins 2 arrêts.'; },
        onSubmit:function(){ return send('PUT','/admin/routes/'+rt.id+'/stops',{stopIds:order}); },
        done:function(){ toast('Arrêts enregistrés',rt.name); mapLoaded=0; loadLignes(); } });
    });
  }
  function loadLignes(){
    var el=document.getElementById('view-lignes');
    if(!el.dataset.built){ el.dataset.built='1';
      section('lignes','Lignes & arrêts','Réseau enregistré sur le serveur (§5.4)','<button class="btn btn-ghost" id="seedBtn"><svg data-l="plus"></svg><span>Importer les données de test</span></button><button class="btn btn-ghost" id="stopAdd"><svg data-l="map-pin"></svg><span>Nouvel arrêt</span></button><button class="btn btn-primary" id="routeAdd"><svg data-l="plus"></svg><span>Nouvelle ligne</span></button>');
      var bar=$('.sec-bar',el); bar.innerHTML=searchBox('Rechercher…'); icons(el);
      $('input',bar).addEventListener('input',debounce(function(e){ lState.search=e.target.value.trim(); lState.page=1; loadLignes(); },400));
      $('#routeAdd').onclick=function(){ routeForm(); }; $('#stopAdd').onclick=function(){ stopForm(); }; $('#seedBtn').onclick=seedForm;
    }
    var tabs=$('.sec-tabs',el);
    tabs.innerHTML='<div class="tabs"><button class="tab'+(lState.tab==='routes'?' on':'')+'" data-t="routes">Lignes</button><button class="tab'+(lState.tab==='stops'?' on':'')+'" data-t="stops">Arrêts</button></div>';
    tabs.onclick=function(e){ var t=e.target.closest('[data-t]'); if(!t) return; lState.tab=t.dataset.t; lState.page=1; loadLignes(); };
    var body=$('.sec-body',el); loading(body);
    if(lState.tab==='routes'){
      get('/routes'+qs({page:lState.page,limit:20,search:lState.search}),15000).then(function(r){
        if(!r.ok){ failed(body,r,loadLignes); return; }
        var items=list(r);
        body.innerHTML='<div class="card">'+table(['Ligne','Départ → Arrivée','Arrêts','Statut',''],items.map(function(rt,i){
          var n=rt._count?rt._count.routeStops:0;
          return '<tr data-row="'+i+'"><td class="strong">'+esc(rt.name)+'</td><td>'+esc(rt.startPoint)+' <span class="muted">→</span> '+esc(rt.endPoint)+'</td><td>'+(n<2?'<span class="tag warn">'+n+' arrêt'+(n>1?'s':'')+'</span>':n+' arrêts')+'</td><td>'+tag(L_ROUTE,rt.status)+'</td>'
            +'<td class="acts-cell"><div class="acts"><button class="btn btn-ghost btn-sm" data-a="show" data-i="'+i+'">Voir</button><button class="btn btn-ghost btn-sm" data-a="stops" data-i="'+i+'">Arrêts</button><button class="btn btn-ghost btn-sm" data-a="edit" data-i="'+i+'">Modifier</button>'
            +(rt.status==='ACTIVE'?'<button class="btn btn-danger btn-sm" data-a="off" data-i="'+i+'">Désactiver</button>':'')+'</div></td></tr>'; }),
          ['Aucune ligne','Crée une ligne, puis définis ses arrêts dans l’ordre.'])+'</div>';
        if(items.length) $('.card',body).appendChild(pager(r,lState.page,function(p){ lState.page=p; loadLignes(); }));
        body.onclick=function(e){ var t=e.target.closest('[data-a]'); if(!t) return; var rt=items[+t.dataset.i];
          if(t.dataset.a==='edit') routeForm(rt); if(t.dataset.a==='stops') routeStopsForm(rt);
          if(t.dataset.a==='off') confirmBox('Désactiver la ligne','« '+esc(rt.name)+' » ne sera plus proposée pour de nouveaux trajets (son historique est conservé).','Désactiver',function(){ return send('DELETE','/admin/routes/'+rt.id); },function(){ toast('Ligne désactivée',rt.name); mapLoaded=0; loadLignes(); });
          if(t.dataset.a==='show'){ var tr=t.closest('tr'), nx=tr.nextElementSibling; if(nx&&nx.classList.contains('sub')){ nx.remove(); return; }
            var sub=document.createElement('tr'); sub.className='sub'; sub.innerHTML='<td colspan="5">Chargement…</td>'; tr.after(sub);
            get('/routes/'+rt.id+'/stops',30000).then(function(s){ var st=list(s);
              function paint(legs,r){ sub.firstChild.innerHTML=!s.ok?esc(errMsg(s)):(st.length?'<div class="stop-list">'+st.map(function(x,k){ return (k?'<span class="arr">'+(legs?'→ '+UniBusCarte.formatDuration(legs[k-1].duration)+' →':'→')+'</span>':'')+'<span class="st"><i>'+x.stopOrder+'</i>'+esc(x.name)+'</span>'; }).join('')+'</div>'
                +(r?'<div class="route-total">Trajet par la route : <b>'+UniBusCarte.formatDistance(r.distance)+' · ~'+UniBusCarte.formatDuration(r.duration)+'</b> <span class="muted">(sans trafic, de bout en bout)</span></div>':(st.length>=2?'<div class="route-total muted">Calcul du trajet routier…</div>':''))
                :'<span class="muted">Aucun arrêt : clique sur « Arrêts » pour en ajouter.</span>'); }
              paint(null,null);
              if(s.ok && st.length>=2 && st.length<=25) UniBusCarte.route(st.map(function(x){ return [+x.longitude,+x.latitude]; }),MAPBOX_TOKEN).then(function(r){ paint(r.legs,r); },function(){ var t=sub.querySelector('.route-total'); if(t) t.textContent='Trajet routier indisponible pour le moment.'; });
            }); }
        };
      });
    } else {
      get('/stops'+qs({page:lState.page,limit:20,search:lState.search}),15000).then(function(r){
        if(!r.ok){ failed(body,r,loadLignes); return; }
        var items=list(r);
        body.innerHTML='<div class="card">'+table(['Arrêt','Coordonnées','Description',''],items.map(function(s,i){
          return '<tr><td class="strong">'+esc(s.name)+'</td><td class="muted">'+(+s.latitude).toFixed(5)+', '+(+s.longitude).toFixed(5)+'</td><td class="muted">'+esc(s.description||'—')+'</td>'
            +'<td class="acts-cell"><div class="acts"><button class="btn btn-ghost btn-sm" data-a="edit" data-i="'+i+'">Modifier</button><button class="btn btn-danger btn-sm" data-a="del" data-i="'+i+'">Supprimer</button></div></td></tr>'; }),
          ['Aucun arrêt','Crée les arrêts avec le bouton « Nouvel arrêt ».'])+'</div>';
        if(items.length) $('.card',body).appendChild(pager(r,lState.page,function(p){ lState.page=p; loadLignes(); }));
        body.onclick=function(e){ var t=e.target.closest('[data-a]'); if(!t) return; var s=items[+t.dataset.i];
          if(t.dataset.a==='edit') stopForm(s);
          if(t.dataset.a==='del') confirmBox('Supprimer l’arrêt','« '+esc(s.name)+' » sera supprimé définitivement. Impossible s’il est encore utilisé par une ligne.','Supprimer',function(){ return send('DELETE','/admin/stops/'+s.id); },function(){ toast('Arrêt supprimé',s.name); mapLoaded=0; loadLignes(); });
        };
      });
    }
  }

  /* ---------- Données de test (phase de test de l'équipe) ----------
     Coordonnées approximatives (±100–300 m) autour de l'Université FHB, Abidjan.
     L'import est idempotent : un arrêt ou une ligne qui existe déjà (même nom) n'est pas recréé. */
  var SEED_STOPS=[
    ['Université FHB (Cocody)',5.3460,-3.9870],['Cité universitaire Mermoz',5.3400,-3.9950],['Cocody Saint-Jean',5.3330,-4.0010],
    ['Plateau (Cité administrative)',5.3245,-4.0180],['Riviéra 2 (carrefour)',5.3520,-3.9740],['Riviéra Palmeraie',5.3700,-3.9550],
    ['Deux Plateaux (Vallons)',5.3600,-3.9960],['Angré Château',5.3880,-3.9850],['Adjamé Gare',5.3560,-4.0230],['Treichville Gare',5.2980,-4.0060]];
  var SEED_ROUTES=[
    {name:'Ligne 1 · Riviéra – Plateau',startPoint:'Riviéra Palmeraie',endPoint:'Plateau',stops:[5,4,0,2,3]},
    {name:'Ligne 2 · Angré – Adjamé',startPoint:'Angré Château',endPoint:'Adjamé Gare',stops:[7,6,0,1,8]}];
  function norm(t){ return String(t||'').trim().toLowerCase(); }
  function seedForm(){
    modal({ title:'Importer les données de test', submit:'Importer',
      hint:'Crée sur le serveur <b>10 arrêts</b> autour de l’Université FHB (coordonnées approximatives) et <b>2 lignes</b> avec leurs arrêts dans l’ordre :<br>• Ligne 1 · Riviéra – Plateau<br>• Ligne 2 · Angré – Adjamé<br><br>Ce qui existe déjà (même nom) n’est pas recréé. Ce sont de vraies données dans la base de l’équipe : préviens-la qu’il s’agit de données de test.',
      onSubmit:function(v,form){
        var btn=form.querySelector('[type=submit]'), made={stops:0,routes:0}, byName={};
        function step(t){ btn.textContent=t; }
        function seq(list,fn){ return list.reduce(function(p,x,i){ return p.then(function(r){ if(r&&r.ok===false) return r; return fn(x,i); }); },Promise.resolve()); }
        function pause(){ return new Promise(function(res){ setTimeout(res,250); }); }   // limite serveur : 60 requêtes / min
        return API.call('/stops'+qs({limit:100})).then(function(r){
          if(!r.ok) return r; list(r).forEach(function(s){ byName[norm(s.name)]=s.id; });
          return seq(SEED_STOPS,function(st,i){
            if(byName[norm(st[0])]) return Promise.resolve();
            step('Arrêts… '+(i+1)+'/'+SEED_STOPS.length);
            return API.call('/admin/stops',{method:'POST',body:{name:st[0],latitude:st[1],longitude:st[2],description:'Arrêt de test'}}).then(function(x){ if(x.ok){ byName[norm(st[0])]=x.data.id; made.stops++; } return pause().then(function(){ return x.ok?null:x; }); });
          });
        }).then(function(r){
          if(r&&r.ok===false) return r;
          return API.call('/routes'+qs({limit:100})).then(function(rr){
            if(!rr.ok) return rr; var existing={}; list(rr).forEach(function(x){ existing[norm(x.name)]=x; });
            return seq(SEED_ROUTES,function(rt,i){
              step('Lignes… '+(i+1)+'/'+SEED_ROUTES.length);
              var ids=rt.stops.map(function(k){ return byName[norm(SEED_STOPS[k][0])]; });
              var ex=existing[norm(rt.name)];
              var create=ex?Promise.resolve({ok:true,data:ex}):API.call('/admin/routes',{method:'POST',body:{name:rt.name,startPoint:rt.startPoint,endPoint:rt.endPoint,status:'ACTIVE'}});
              return create.then(function(c){
                if(!c.ok) return c; if(!ex) made.routes++;
                if(ex && ex._count && ex._count.routeStops>=2) return null;   // ligne déjà configurée : on n'y touche pas
                return pause().then(function(){ return API.call('/admin/routes/'+c.data.id+'/stops',{method:'PUT',body:{stopIds:ids}}); }).then(function(x){ return x.ok?null:x; });
              });
            });
          });
        }).then(function(r){ cache={}; mapLoaded=0; if(r&&r.ok===false) return r; return {ok:true,data:made}; });
      },
      done:function(r){ var m=r.data; toast('Données de test importées',m.stops+' arrêt(s) et '+m.routes+' ligne(s) créés'); lState.tab='routes'; loadLignes(); } });
  }
  /* ---------- Mon mot de passe — POST /auth/change-password ---------- */
  function changePwdForm(){
    modal({ title:'Changer mon mot de passe', submit:'Changer',
      hint:'Après le changement, toutes tes sessions sont fermées : tu devras te reconnecter avec le nouveau mot de passe.',
      body:fld('currentPassword','Mot de passe actuel',{type:'password',full:true})+fld('newPassword','Nouveau mot de passe',{type:'password',ph:'8 caractères minimum'})+fld('confirm','Confirmer',{type:'password'}),
      validate:function(v){ if(!v.currentPassword) return 'Saisis ton mot de passe actuel.'; if((v.newPassword||'').length<8) return 'Le nouveau mot de passe doit faire au moins 8 caractères.';
        if(v.newPassword!==v.confirm) return 'Les deux nouveaux mots de passe ne correspondent pas.'; if(v.newPassword===v.currentPassword) return 'Le nouveau mot de passe doit être différent de l\'actuel.'; },
      onSubmit:function(v){ return API.call('/auth/change-password',{method:'POST',body:{currentPassword:v.currentPassword,newPassword:v.newPassword}}); },
      done:function(){ APP.logout('Mot de passe changé. Reconnecte-toi avec ton nouveau mot de passe.'); } });
  }
  var pb=document.getElementById('pwdBtn'); if(pb) pb.addEventListener('click',changePwdForm);

  /* =========================================================
     TRAJETS — /admin/trips
     ========================================================= */
  var tState={page:1,status:''};
  function tripForm(){
    Promise.all([ get('/routes'+qs({status:'ACTIVE',limit:100}),30000), get('/buses'+qs({status:'ACTIVE',limit:100}),30000), get('/admin/drivers'+qs({limit:100}),30000) ]).then(function(rr){
      var bad=rr.filter(function(x){ return !x.ok; })[0]; if(bad){ toast('Erreur',errMsg(bad)); return; }
      var routes=list(rr[0]), buses=list(rr[1]), drivers=list(rr[2]).filter(function(d){ return d.user.status==='ACTIVE'; });
      if(!routes.length||!buses.length||!drivers.length){ toast('Impossible de programmer','Il faut au moins une ligne active, un bus actif et un chauffeur actif.'); return; }
      var start=new Date(Date.now()+30*60000-new Date().getTimezoneOffset()*60000).toISOString().slice(0,16);
      modal({ title:'Programmer un trajet', hint:'Le chauffeur doit être <b>affecté à ce bus</b> à cette date (section Chauffeurs & étudiants), et la ligne doit avoir au moins 2 arrêts.',
        body:fld('routeId','Ligne',{full:true,select:routes.map(function(x){ return '<option value="'+x.id+'">'+esc(x.name)+'</option>'; }).join('')})
          +fld('driverId','Chauffeur',{select:drivers.map(function(d){ return '<option value="'+d.id+'" data-bus="'+(d.currentAssignment?d.currentAssignment.bus.id:'')+'">'+esc(d.user.name)+(d.currentAssignment?' (bus '+esc(d.currentAssignment.bus.busNumber)+')':'')+'</option>'; }).join('')})
          +fld('busId','Bus',{select:buses.map(function(b){ return '<option value="'+b.id+'">Bus '+esc(b.busNumber)+'</option>'; }).join('')})
          +fld('scheduledStart','Départ prévu',{type:'datetime-local',value:start,full:true}),
        init:function(f){ var d=f.elements.driverId, b=f.elements.busId; function sync(){ var o=d.options[d.selectedIndex]; if(o&&o.dataset.bus&&b.querySelector('option[value="'+o.dataset.bus+'"]')) b.value=o.dataset.bus; } d.onchange=sync; sync(); },
        validate:function(v){ if(!v.routeId||!v.busId||!v.driverId) return 'Choisis une ligne, un bus et un chauffeur.'; if(!v.scheduledStart) return 'Choisis une date et une heure de départ.'; },
        onSubmit:function(v){ return send('POST','/admin/trips',{routeId:v.routeId,busId:v.busId,driverId:v.driverId,scheduledStart:new Date(v.scheduledStart).toISOString()}); },
        done:function(){ toast('Trajet programmé',''); loadTrajets(); } });
    });
  }
  function loadTrajets(){
    var el=document.getElementById('view-trajets');
    if(!el.dataset.built){ el.dataset.built='1';
      section('trajets','Trajets','Programmation et suivi (§5.5)','<button class="btn btn-primary" id="tripAdd"><svg data-l="plus"></svg><span>Programmer un trajet</span></button>');
      var bar=$('.sec-bar',el); bar.innerHTML='<select class="sel">'+opts(L_TRIP,tState.status,'Tous les statuts')+'</select>';
      $('select',bar).onchange=function(e){ tState.status=e.target.value; tState.page=1; loadTrajets(); };
      $('#tripAdd').onclick=tripForm;
    }
    var body=$('.sec-body',el); loading(body);
    get('/admin/trips'+qs({page:tState.page,limit:20,status:tState.status}),15000).then(function(r){
      if(!r.ok){ failed(body,r,loadTrajets); return; }
      var items=list(r);
      body.innerHTML='<div class="card">'+table(['Départ prévu','Ligne','Bus','Chauffeur','Statut','Démarré / terminé',''],items.map(function(t,i){
        var can=['SCHEDULED','ACTIVE','PAUSED'].indexOf(t.status)>-1;
        return '<tr><td class="strong">'+fmtDT(t.scheduledStart)+'</td><td>'+esc(t.route?t.route.name:'—')+'</td><td>'+(t.bus?'<span class="num-badge">'+esc(t.bus.busNumber)+'</span>':'—')+'</td><td>'+esc(t.driver&&t.driver.user?t.driver.user.name:'—')+'</td><td>'+tag(L_TRIP,t.status)+'</td>'
          +'<td class="muted">'+(t.startedAt?fmtDT(t.startedAt):'—')+(t.endedAt?'<br>'+fmtDT(t.endedAt):'')+'</td><td class="acts-cell">'+(can?'<button class="btn btn-danger btn-sm" data-a="cancel" data-i="'+i+'">Annuler</button>':'')+'</td></tr>'; }),
        ['Aucun trajet',tState.status?'Aucun trajet avec ce statut.':'Programme un trajet avec le bouton ci-dessus.'])+'</div>';
      if(items.length) $('.card',body).appendChild(pager(r,tState.page,function(p){ tState.page=p; loadTrajets(); }));
      body.onclick=function(e){ var t=e.target.closest('[data-a]'); if(!t) return; var tr=items[+t.dataset.i];
        confirmBox('Annuler le trajet','Trajet du '+fmtDT(tr.scheduledStart)+' — '+esc(tr.route?tr.route.name:'')+(tr.status!=='SCHEDULED'?'<br><b>Ce trajet est en cours :</b> le bus disparaîtra de la carte.':''),'Annuler le trajet',function(){ return send('POST','/admin/trips/'+tr.id+'/cancel'); },function(){ toast('Trajet annulé',''); loadTrajets(); });
      };
    });
  }

  /* =========================================================
     INCIDENTS — GET /incidents · PATCH /incidents/:id/status
     ========================================================= */
  var iState={page:1,status:'',type:''};
  var NEXT={NEW:[['IN_PROGRESS','Prendre en charge','btn-ghost'],['RESOLVED','Résoudre','btn-primary']],IN_PROGRESS:[['RESOLVED','Résoudre','btn-primary']],RESOLVED:[['IN_PROGRESS','Rouvrir','btn-ghost']]};
  function loadIncidents(){
    var el=document.getElementById('view-incidents');
    if(!el.dataset.built){ el.dataset.built='1';
      section('incidents','Incidents','Signalements des chauffeurs et étudiants (§5.6)','');
      var bar=$('.sec-bar',el); bar.innerHTML='<select class="sel" data-k="status">'+opts(L_INC,iState.status,'Tous les statuts')+'</select><select class="sel" data-k="type">'+opts(L_INC_TYPE,iState.type,'Tous les types')+'</select>';
      bar.onchange=function(e){ iState[e.target.dataset.k]=e.target.value; iState.page=1; loadIncidents(); };
    }
    var body=$('.sec-body',el); loading(body);
    get('/incidents'+qs({page:iState.page,limit:20,status:iState.status,type:iState.type}),10000).then(function(r){
      if(!r.ok){ failed(body,r,loadIncidents); return; }
      var items=list(r);
      body.innerHTML='<div class="card">'+table(['Signalé','Type','Description','Bus · ligne','Par','Statut',''],items.map(function(x,i){
        return '<tr><td class="strong">'+fmtDT(x.createdAt)+'<div class="muted">'+ago(x.createdAt)+'</div></td><td>'+esc(L_INC_TYPE[x.type]||x.type)+'</td><td style="max-width:320px">'+esc(x.description)+'</td>'
          +'<td>'+(x.bus?'<span class="num-badge">'+esc(x.bus.busNumber)+'</span> ':'')+'<span class="muted">'+esc(x.trip&&x.trip.route?x.trip.route.name:(x.bus?'':'—'))+'</span></td>'
          +'<td>'+(x.reportedBy?esc(x.reportedBy.name)+'<div class="muted">'+esc(L_ROLE[x.reportedBy.role]||'')+'</div>':'—')+'</td><td>'+tag(L_INC,x.status)+'</td>'
          +'<td class="acts-cell"><div class="acts">'+(NEXT[x.status]||[]).map(function(n){ return '<button class="btn '+n[2]+' btn-sm" data-s="'+n[0]+'" data-i="'+i+'">'+n[1]+'</button>'; }).join('')+'</div></td></tr>'; }),
        ['Aucun incident',iState.status||iState.type?'Aucun incident avec ces filtres.':'Rien à signaler pour le moment.'])+'</div>';
      if(items.length) $('.card',body).appendChild(pager(r,iState.page,function(p){ iState.page=p; loadIncidents(); }));
      body.onclick=function(e){ var t=e.target.closest('[data-s]'); if(!t) return; var x=items[+t.dataset.i]; t.disabled=true;
        send('PATCH','/incidents/'+x.id+'/status',{status:t.dataset.s}).then(function(res){
          if(!res.ok){ t.disabled=false; toast('Erreur',errMsg(res)); return; }
          toast('Incident : '+L_INC[t.dataset.s][0].toLowerCase(),L_INC_TYPE[x.type]||''); loadIncidents(); get('/admin/stats',0).then(function(s){ if(s.ok) updateBadges(s.data); }); });
      };
    });
  }

  /* ---------- Navigation ---------- */
  var LOADERS={ dashboard:loadDashboard, bus:loadBus, personnes:function(){ loadPersonnes(); }, lignes:loadLignes, trajets:loadTrajets, incidents:loadIncidents,
    supervision:function(){ ensureMap(); loadMapData(false); if(!socket) refreshPositions(); } };
  var started=false;
  function start(){ if(started) return; started=true; var v=APP.current(); (LOADERS[v]||loadDashboard)(); if(v!=='dashboard') get('/admin/stats',15000).then(function(r){ if(r.ok) updateBadges(r.data); }); }
  document.addEventListener('unibus:view',function(e){ if(!started) return; var f=LOADERS[e.detail]; if(f) f(); });
  document.addEventListener('unibus:login',start);
  document.addEventListener('unibus:logout',function(){ started=false; disconnectAll();
    ['bus','personnes','lignes','trajets','incidents'].forEach(function(v){ var el=document.getElementById('view-'+v); if(el){ el.innerHTML=''; delete el.dataset.built; } });
    var d=$('#dashBody'); if(d){ d.innerHTML='<div class="card loading-card">Chargement des données du serveur…</div>'; delete d.dataset.loaded; } });
  // Recherche globale (barre du haut) : cherche dans la section Bus
  var gs=document.getElementById('globalSearch');
  if(gs) gs.addEventListener('keydown',function(e){ if(e.key!=='Enter') return; busState.search=gs.value.trim(); busState.page=1; APP.setView('bus'); var i=document.querySelector('#view-bus .sec-search input'); if(i) i.value=busState.search; });
  if(!document.getElementById('app').hidden) start();
})();
