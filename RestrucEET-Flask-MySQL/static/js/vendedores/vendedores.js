/* ============================================================
   STATUS DEFINITIONS
   ============================================================ */

const STATUS_DEFS = [
  { key: 'surtiendo',  label: 'Surtiendo',  icon: '📋', color: '--c-surtiendo',  soft: '--c-surtiendo-soft'  },
  { key: 'surtido',    label: 'Surtido',    icon: '📦', color: '--c-surtido',    soft: '--c-surtido-soft'    },
  { key: 'empacando',  label: 'Empacando',  icon: '🧰', color: '--c-empacando',  soft: '--c-empacando-soft'  },
  { key: 'empacado',   label: 'Empacado',   icon: '✅', color: '--c-empacado',   soft: '--c-empacado-soft'   },
  { key: 'enviado',    label: 'En camino',  icon: '📤', color: '--c-enviado',    soft: '--c-enviado-soft'    },
  { key: 'entregado',  label: 'Entregado',  icon: '📍', color: '--c-entregado',  soft: '--c-entregado-soft'  },
];

const STATUS_MAP = {
  'surtiendo':       'surtiendo',
  'pendiente':       'surtido',
  'en curso':        'empacando',
  'surtido':         'empacado',
  'surtido parcial': 'empacado',
  'enviado':         'enviado',
  'empaque':         'empacando',
};

/* ============================================================
   ESTADO Y REFERENCIAS DOM
   ============================================================ */
let searchTimer = null;
let currentOrder = null;
let currentSearchId = 0;
let currentPage = 1;

const els = {
  searchInput: document.getElementById('searchInput'),
  clearSearch: document.getElementById('clearSearch'),
  resultsList: document.getElementById('resultsList'),
  resultsCount: document.getElementById('resultsCount'),
  resultsCards: document.getElementById('resultsCards'),
  emptyState: document.getElementById('emptyState'),
  noResults: document.getElementById('noResults'),
  loadingState: document.getElementById('loadingState'),
  orderDetail: document.getElementById('orderDetail'),
  backBtn: document.getElementById('backBtn'),
  prevPageBtn: document.getElementById('prevPageBtn'),
  nextPageBtn: document.getElementById('nextPageBtn'),
  pageNumbers: document.getElementById('pageNumbers'),
  paginationControls: document.getElementById('paginationControls')
};

/* ============================================================
   API
   ============================================================ */
async function fetchOrder(query, page = 1) {
  const q = encodeURIComponent(query.trim());
  let url = `/api/tracking/orden?q=${q}&page=${page}`;
  
  const almacen = document.getElementById('almacenFilter')?.value;
  if (almacen) url += `&grupo_almacen=${encodeURIComponent(almacen)}`;

  const status = document.getElementById('statusFilter')?.value;
  if (status) url += `&status=${encodeURIComponent(status)}`;

  const fInicio = document.getElementById('fechaInicioFilter')?.value;
  if (fInicio) url += `&fecha_inicio=${encodeURIComponent(fInicio)}`;

  const fFin = document.getElementById('fechaFinFilter')?.value;
  if (fFin) url += `&fecha_fin=${encodeURIComponent(fFin)}`;

  const res = await fetch(url, { credentials: 'same-origin' });
  if (res.status === 404) return null;
  if (!res.ok) throw new Error(`HTTP ${res.status}`);
  return res.json();
}

async function fetchOrderDetail(ordenSurtido) {
  const url = `/api/tracking/orden?orden_surtido=${encodeURIComponent(ordenSurtido)}`;
  const res = await fetch(url, { credentials: 'same-origin' });
  if (res.status === 404) return null;
  if (!res.ok) throw new Error(`HTTP ${res.status}`);
  return res.json();
}

/* ============================================================
   BÚSQUEDA Y RENDERIZADO
   ============================================================ */
function runSearch(query, targetPage = 1) {
  const almacen = document.getElementById('almacenFilter')?.value;
  const status = document.getElementById('statusFilter')?.value;
  const fInicio = document.getElementById('fechaInicioFilter')?.value;
  const fFin = document.getElementById('fechaFinFilter')?.value;

  const hasCriteria = query.trim() || almacen || status || fInicio || fFin;
  els.clearSearch.hidden = !hasCriteria;
  clearTimeout(searchTimer);

  if (!hasCriteria) {
    show(els.emptyState);
    hide(els.resultsList, els.noResults, els.orderDetail, els.loadingState);
    return;
  }

  show(els.loadingState);
  hide(els.emptyState, els.resultsList, els.noResults, els.orderDetail);

  searchTimer = setTimeout(async () => {
    const searchId = ++currentSearchId;
    currentPage = targetPage;

    try {
      const data = await fetchOrder(query, currentPage);
      if (searchId !== currentSearchId) return;

      hide(els.loadingState);

      if (!data) {
        show(els.noResults);
        hide(els.orderDetail, els.resultsList); 
        return;
      }

      if (data.multiple) {
        renderResultsList(data.ordenes, data.fuente, data.pagination);
        return;
      }

      currentOrder = buildOrder(data, query.trim());
      renderOrder(currentOrder, false);

    } catch (err) {
      if (searchId !== currentSearchId) return;
      hide(els.loadingState, els.orderDetail, els.resultsList); 
      show(els.noResults);
      console.error('Error:', err);
    }
  }, 400);
}

async function openOrderDetail(ordenSurtido) {
  const searchId = ++currentSearchId;
  show(els.loadingState);
  hide(els.resultsList, els.emptyState, els.noResults, els.orderDetail); 
  
  try {
    const data = await fetchOrderDetail(ordenSurtido);
    if (searchId !== currentSearchId) return;
    
    hide(els.loadingState);
    if (!data || data.multiple) {
      show(els.noResults);
      return;
    }
    currentOrder = buildOrder(data, String(ordenSurtido));
    renderOrder(currentOrder, true);
  } catch (err) {
    if (searchId !== currentSearchId) return;
    hide(els.loadingState, els.orderDetail, els.resultsList);
    show(els.noResults);
    console.error('Error al cargar detalle:', err);
  }
}

function statusIndex(key) {
  const normalized = (key || '').toLowerCase().trim();
  const mapped = STATUS_MAP[normalized] ?? normalized;
  const idx = STATUS_DEFS.findIndex(d => d.key === mapped);
  return idx >= 0 ? idx : 0;
}

function buildEnviadoPor(envio) {
  if (!envio) return '—';
  const paq = (envio.paqueteria || '').toLowerCase();
  if (paq === 'local') return envio.chofer || '—';
  return envio.paqueteria || '—';
}

function buildOrder(data, searchQuery) {
  if (data.fuente === 'local') {
    return {
      id:                 data.orden_surtido ?? searchQuery,
      reference:          data.referencia || '—',
      client:             data.cliente || '—',
      date:               data.fecha_pedido ? data.fecha_pedido.split('T')[0] : null,
      currentStatusIndex: statusIndex(data.status),
      statusTimes:        data.tiempos || {},
      items:              (data.contenido || []).map(it => ({
        sku:     it.sku,
        name:    it.descripcion,
        qty:     it.cantidad,
        serials: it.series || [],
      })),
      incidents:          data.incidencias || [],
      factura:            data.factura || null,
      carrier:            data.envio?.paqueteria || '—',
      cajas:              data.cajas || [],
      empacador:          data.empacador || '—',
      enviadoPor:         buildEnviadoPor(data.envio),
      trackingNumber:     data.envio?.guia || '—',
      guiasPaqueteria:    data.envio?.guias || [],
      grupoAlmacen:       data.grupo_almacen || '—',
      facturaFirmada:     data.factura_firmada || null,
      evidence:           data.evidencias || {},
      fuente:             'local',
    };
  }
  return {
    id:                 data.orden_surtido ?? searchQuery,
    reference:          data.referencia || '—',
    client:             data.cliente || '—',
    date:               data.fecha_pedido ? data.fecha_pedido.split('T')[0] : null,
    currentStatusIndex: statusIndex(data.situacion),
    statusTimes:        {},
    items:              [],
    incidents:          [],
    factura:            data.factura || null,
    carrier:            '—',
    empacador:          '—',
    enviadoPor:         '—',
    trackingNumber:     '—',
    guiasPaqueteria:    [],
    grupoAlmacen:       '—',
    facturaFirmada:     null,
    evidence:           [],
    fuente:             'erp',
    situacion:          data.situacion,
  };
}

function show(...elements) { elements.forEach(e => { if (e) e.hidden = false; }); }
function hide(...elements) { elements.forEach(e => { if (e) e.hidden = true;  }); }

function renderResultsList(ordenes, fuente, pagination) {
  show(els.resultsList);
  els.resultsCards.innerHTML = '';
  els.resultsCount.textContent = `${pagination ? pagination.total_records : ordenes.length} órdenes encontradas — selecciona una para ver su progreso`;

  ordenes.forEach(o => {
    const status = STATUS_DEFS[statusIndex(o.status)];
    const fecha = o.fecha_pedido ? formatDate(o.fecha_pedido.split('T')[0]) : '—';
    const card = document.createElement('div');
    card.className = 'result-card';
    card.innerHTML = `
      <div class="result-card__left">
        <span class="result-card__client">${o.cliente || '—'}</span>
        <span class="result-card__meta">
          <span># ${o.orden_surtido}</span>
          <span>🏷 ${o.referencia || '—'}</span>
        </span>
      </div>
      <div class="result-card__right">
        <span class="result-card__date">${fecha}</span>
        <span class="status-badge status-badge--${status.key}">${status.label}</span>
      </div>
    `;
    card.addEventListener('click', () => openOrderDetail(o.orden_surtido));
    els.resultsCards.appendChild(card);
  });

  if (pagination && pagination.total_pages > 1) {
    els.paginationControls.style.display = 'flex';
    els.prevPageBtn.disabled = pagination.page <= 1;
    els.nextPageBtn.disabled = pagination.page >= pagination.total_pages;

    els.pageNumbers.innerHTML = '';
    
    const total = pagination.total_pages;
    const current = pagination.page;
    const ventana = 2; 

    for (let i = 1; i <= total; i++) {
      if (i === 1 || i === total || Math.abs(i - current) <= ventana) {
        const btn = document.createElement('button');
        btn.className = 'btn-outline';
        btn.style.padding = '6px 12px';
        btn.textContent = i;
        
        if (i === current) {
          btn.style.backgroundColor = 'var(--text-main, #0f172a)';
          btn.style.color = '#ffffff';
          btn.style.borderColor = 'var(--text-main, #0f172a)';
          btn.style.cursor = 'default';
        } else {
          btn.addEventListener('click', () => runSearch(els.searchInput.value, i));
        }
        els.pageNumbers.appendChild(btn);
        
      } else if (i === current - ventana - 1 || i === current + ventana + 1) {
        const dots = document.createElement('span');
        dots.textContent = '...';
        dots.style.padding = '6px 8px';
        dots.style.color = 'var(--text-muted, #64748b)';
        els.pageNumbers.appendChild(dots);
      }
    }
  } else {
    els.paginationControls.style.display = 'none';
  }
}

function renderOrder(order, cameFromList) {
  hide(els.emptyState, els.noResults, els.resultsList, els.loadingState);
  show(els.orderDetail);

  const almacenNormalizado = (order.grupoAlmacen || '')
    .toLowerCase()
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "");

  if (almacenNormalizado.includes('almacenes mexico')) {
    const warningModal = document.getElementById('warningModal');
    if (warningModal) {
      warningModal.hidden = false;
    }
  }

  els.backBtn.hidden = !cameFromList;
  if (cameFromList) {
    els.backBtn.onclick = () => {
      hide(els.orderDetail);
      show(els.resultsList);
    };
  }

  document.getElementById('clientName').textContent = order.client;
  document.getElementById('orderDate').textContent  = order.date ? formatDate(order.date) : '—';
  document.getElementById('orderId').textContent    = `#${order.id}`;
  document.getElementById('orderRef').textContent   = order.reference;

  const spanAlmacen = document.getElementById('orderAlmacen');
  if (spanAlmacen) {
    spanAlmacen.textContent = order.grupoAlmacen;
  }

  const facturaWrap = document.getElementById('orderFacturaWrap');
  if (facturaWrap) {
    facturaWrap.hidden = !order.factura;
    document.getElementById('orderFactura').textContent = order.factura || '';
  }

  const status = STATUS_DEFS[order.currentStatusIndex];
  const badge  = document.getElementById('statusBadge');
  if (badge) {
    badge.className   = `status-badge status-badge--${status.key}`;
    badge.textContent = status.label;
  }

  const sourceBadge = document.getElementById('sourceBadge');
  if (sourceBadge) {
    sourceBadge.textContent = order.fuente === 'erp' ? 'ERP' : 'Local';
    sourceBadge.dataset.fuente = order.fuente;
    sourceBadge.hidden = false;
  }

  renderTimeline(order);
  renderItems(order);
  renderIncidents(order);

  const empaqueCard = document.getElementById('empaqueCard');
  if (empaqueCard) {
    if (order.currentStatusIndex >= 3 && order.cajas && order.cajas.length > 0) {
      empaqueCard.hidden = false;
      renderEmpaque(order);
    } else {
      empaqueCard.hidden = true;
    }
  }

  const isLocal = (order.carrier || '').toLowerCase().trim() === 'local';

  const carrierName = document.getElementById('carrierName');
  if (carrierName) carrierName.textContent = isLocal ? 'Local' : order.carrier;

  const guiaGroup = document.getElementById('guiaPaqueteriaGroup');
  if (guiaGroup) guiaGroup.style.display = isLocal ? 'none' : 'flex';

  const guiaLocalGroup = document.getElementById('guiaLocalGroup');
  if (guiaLocalGroup) guiaLocalGroup.style.display = isLocal ? 'flex' : 'none';

  const trackingNumber = document.getElementById('trackingNumber');
  if (trackingNumber) {
    trackingNumber.textContent = isLocal ? order.id : order.trackingNumber;
  }

  if (!isLocal) renderGuiasPaqueteria(order);

  const empacadorName = document.getElementById('empacadorName');
  if (empacadorName) empacadorName.textContent = order.empacador;

  renderEvidence(order);

  const downloadPdf = document.getElementById('downloadPdf');
  if (downloadPdf) downloadPdf.onclick = () => generatePdf(order);
  
  const downloadExcel = document.getElementById('downloadExcel');
  if (downloadExcel) downloadExcel.onclick = () => generateExcel(order);

  window.scrollTo({ top: 0, behavior: 'smooth' });

  // LÓGICA DEL BOTÓN DE FACTURA FIRMADA
  const btnFacturaFirmada = document.getElementById('btnFacturaFirmada');
  if (btnFacturaFirmada) btnFacturaFirmada.onclick = async () => {
    try {
      const resp = await fetch(order.facturaFirmada, { credentials: 'same-origin' });

      if (resp.redirected && resp.url.includes('/login')) {
        throw new Error('Sesión expirada. Vuelve a iniciar sesión.');
      }

      const contentType = resp.headers.get('content-type') || '';
      if (!resp.ok || !contentType.startsWith('image/')) {
        throw new Error(`Respuesta inválida (${resp.status}, ${contentType})`);
      }

      const blob = await resp.blob();
      const url  = URL.createObjectURL(blob);
      const nombreArchivo = order.facturaFirmada.split('/').pop() || `factura_firmada_${order.id}.png`;

      const enlaceDescarga = document.createElement('a');
      enlaceDescarga.href = url;
      enlaceDescarga.download = nombreArchivo;
      document.body.appendChild(enlaceDescarga);
      enlaceDescarga.click();
      document.body.removeChild(enlaceDescarga);
      URL.revokeObjectURL(url);
    } catch (err) {
      console.error('Error al descargar factura firmada:', err);
      alert(err.message || 'No se pudo descargar la factura firmada.');
    }
  };
}

function formatDate(isoDate) {
  const [y, m, d] = isoDate.split('-');
  const meses = ['enero','febrero','marzo','abril','mayo','junio','julio','agosto','septiembre','octubre','noviembre','diciembre'];
  return `${parseInt(d, 10)} de ${meses[parseInt(m, 10) - 1]} de ${y}`;
}

function renderTimeline(order) {
  const timeline = document.getElementById('timeline');
  timeline.innerHTML = '';

  STATUS_DEFS.forEach((def, idx) => {
    const isActive  = idx === order.currentStatusIndex;
    const isPending = idx > order.currentStatusIndex;
    const info      = order.statusTimes[def.key];

    const step = document.createElement('div');
    step.className = `timeline-step ${isActive ? 'timeline-step--active' : ''} ${isPending ? 'timeline-step--pending' : ''}`;

    const colorVar = isPending ? 'var(--c-pending)' : `var(${def.color})`;
    const softVar  = isPending ? 'var(--c-pending-soft)' : `var(${def.soft})`;
    step.style.setProperty('--step-color', colorVar);
    step.style.setProperty('--step-soft', softVar);

    step.innerHTML = `
      <div class="timeline-step__connector ${!isPending ? 'timeline-step__connector--done' : ''}">
        ${info ? `
          <div class="timeline-step__connector-stack">
            ${info.duration ? `<span class="timeline-step__connector-duration" title="Tiempo activo trabajando en esta etapa">⏱ ${info.duration}</span>` : ''}
            ${info.tiempo_muerto ? `<span class="timeline-step__connector-deadtime" title="Tiempo muerto / tiempo pausado">⏸ ${info.tiempo_muerto}</span>` : ''}
          </div>
        ` : ''}
      </div>
      <div class="timeline-step__icon">${def.icon}</div>
      <div class="timeline-step__label">${def.label}</div>
      ${(def.key === 'empacando' || def.key === 'empacado') && order.empacador !== '—'
        ? `<div class="timeline-step__time">👤 ${order.empacador}</div>`
        : ''}
      ${def.key === 'enviado' && order.enviadoPor !== '—'
        ? `<div class="timeline-step__time">🚚 ${order.enviadoPor}</div>`
        : ''}
      ${def.key === 'entregado' && info && info.recibido_por
        ? `<div class="timeline-step__time">🖊️ ${info.recibido_por}</div>`
        : ''}
      <div class="timeline-step__time">${info ? info.time : '—'}</div>
    `;
    timeline.appendChild(step);
  });
}

function renderItems(order) {
  document.getElementById('skuCount').textContent = order.items.length > 0 ? `${order.items.length} SKUs` : '';
  const list = document.getElementById('itemsList');
  list.innerHTML = '';

  if (order.items.length === 0) {
    list.innerHTML = `<p style="color:var(--text-faint);font-size:13px;margin:12px 0 0;">Detalle de productos no disponible.</p>`;
    return;
  }

  order.items.forEach(item => {
    const row = document.createElement('div');
    row.className = 'item-row';
    row.innerHTML = `
      <div class="item-row__head">
        <span class="item-row__sku">${item.sku}</span>
        <span class="item-row__name">${item.name}</span>
        <span class="item-row__qty">×${item.qty}</span>
        <span class="item-row__chevron">⌄</span>
      </div>
      <div class="item-row__serials">
        <div class="serials-inner">
          <div class="invisible-scroll">
            ${item.serials.map(s => `<span class="serial-chip">${s}</span>`).join('')}
          </div>
        </div>
      </div>
    `;
    row.querySelector('.item-row__head').addEventListener('click', () => row.classList.toggle('open'));
    list.appendChild(row);
  });

  const toggle  = document.getElementById('itemsToggle');
  const chevron = document.getElementById('itemsChevron');
  toggle.onclick = () => {
    const collapsed = list.style.display === 'none';
    list.style.display = collapsed ? 'flex' : 'none';
    chevron.classList.toggle('chevron--collapsed', !collapsed);
  };
}

const EVIDENCE_TYPES = [
  { key: 'ANTES_PESO',   label: 'Antes de pesar',    icon: '⚖️', tint: '#4C6FFF' },
  { key: 'DESPUES_PESO', label: 'Después de pesar',  icon: '📦', tint: '#31B679' },
  { key: 'FOTO_FACTURA', label: 'Factura firmada',   icon: '🧾', tint: '#F2A93B' },
  { key: 'FOTO_ENTREGA', label: 'Entrega',           icon: '🚚', tint: '#E4574C' },
];

const INCIDENT_ORIGIN_LABELS = {
  orden: '📄 Orden',
  envio: '🚚 Envío',
};

function renderIncidents(order) {
  const card  = document.getElementById('incidentsCard');
  const list  = document.getElementById('incidentsList');
  const count = document.getElementById('incidentCount');
  if (!card) return;

  const incidents = order.incidents || [];
  list.innerHTML = '';
  count.textContent = incidents.length > 0 ? `${incidents.length}` : '';

  if (incidents.length === 0) {
    list.innerHTML = `<p style="color:var(--text-faint);font-size:13px;margin:12px 0 0;">Sin incidencias registradas para esta orden.</p>`;
    return;
  }

  incidents.forEach(inc => {
    const row = document.createElement('div');
    row.className = 'incident-row incident-row--clickable';
    row.style.cursor = 'pointer';
    const origen  = INCIDENT_ORIGIN_LABELS[inc.origen] || inc.origen;
    const detalle = [inc.sku, inc.serie].filter(Boolean).join(' · ');
    const fecha   = inc.fecha ? formatDate(inc.fecha.split('T')[0]) : '';
    row.innerHTML = `
      <div class="incident-row__head">
        <span class="incident-row__origin">${origen}</span>
        <span class="incident-row__type">${inc.tipo || ''}</span>
        <span class="incident-row__date">${fecha}</span>
      </div>
      ${detalle ? `<div class="incident-row__detail">${detalle}</div>` : ''}
      <div class="incident-row__desc">${inc.descripcion || ''}</div>
    `;
    row.addEventListener('click', () => {
      const url = `incidencia.html?origen=${encodeURIComponent(inc.origen)}&id=${encodeURIComponent(inc.id)}&orden=${encodeURIComponent(order.id)}`;
      window.location.href = url;
    });
    list.appendChild(row);
  });
}

function renderGuiasPaqueteria(order) {
  const container = document.getElementById('enviosGuiasList');
  if (!container) return;

  const guias = order.guiasPaqueteria || [];
  container.innerHTML = '';

  if (guias.length === 0) {
    container.innerHTML = `<span class="carrier-block__tracking">—</span>`;
    return;
  }

  guias.forEach(g => {
    const chip = document.createElement('span');
    chip.className = 'serial-chip';
    chip.style.cursor = 'pointer';
    chip.title = 'Ver tracking de esta guía';
    chip.textContent = g;
    chip.addEventListener('click', () => {
      const url = `guia.html?guia=${encodeURIComponent(g)}&orden=${encodeURIComponent(order.id)}`;
      window.location.href = url;
    });
    container.appendChild(chip);
  });
}

function renderEvidence(order) {
  const grid = document.getElementById('evidenceGrid');
  grid.innerHTML = '';

  const evidencia = order.evidence || {};
  const gruposConContenido = EVIDENCE_TYPES.filter(t => (evidencia[t.key] || []).length > 0);

  if (gruposConContenido.length === 0) {
    grid.innerHTML = `<p style="grid-column:1/-1;color:var(--text-faint);font-size:13px;margin:0;">Aún no hay evidencias registradas para esta orden.</p>`;
    return;
  }

  gruposConContenido.forEach(type => {
    const urls = evidencia[type.key] || [];

    const seccion = document.createElement('div');
    seccion.className = 'evidence-group';

    const header = document.createElement('button');
    header.type = 'button';
    header.className = 'evidence-group-header';
    header.innerHTML = `<span>${type.label}</span><span class="evidence-group-arrow">▸</span>`;

    const contenido = document.createElement('div');
    contenido.className = 'evidence-group-content';
    contenido.hidden = true;

    urls.forEach((url, idx) => {
      const thumb = document.createElement('div');
      thumb.className = 'evidence-thumb';
      thumb.style.cursor = 'pointer';
      thumb.style.background = `linear-gradient(160deg, ${type.tint} 0%, ${shade(type.tint, -18)} 100%)`;
      thumb.innerHTML = `
        <div style="display:flex;align-items:center;justify-content:center;height:100%;font-size:34px;">${type.icon}</div>
        <img src="${url}" alt="${type.label} ${idx + 1}" loading="lazy"
             style="position:absolute;inset:0;width:100%;height:100%;object-fit:cover;display:block;"
             onerror="this.remove();">
        <div class="evidence-thumb__caption">${type.label}</div>
      `;
      thumb.addEventListener('click', () => openEvidencePreview(url, type.label));
      contenido.appendChild(thumb);
    });

    header.addEventListener('click', () => {
      contenido.hidden = !contenido.hidden;
      header.classList.toggle('is-open', !contenido.hidden);
    });

    seccion.appendChild(header);
    seccion.appendChild(contenido);
    grid.appendChild(seccion);
  });
}

function openEvidencePreview(url, label) {
  closeEvidencePreview();

  const overlay = document.createElement('div');
  overlay.className = 'modal-overlay';
  overlay.id = 'evidencePreviewOverlay';
  overlay.innerHTML = `
    <div class="evidence-modal-content">
      <button type="button" class="evidence-modal-close" aria-label="Cerrar">&times;</button>
      <div class="evidence-modal-caption">${label}</div>
      <img src="${url}" alt="${label}" class="evidence-modal-img">
      <button type="button" class="evidence-modal-download">Descargar</button>
    </div>
  `;
  document.body.appendChild(overlay);

  const cerrar = () => overlay.remove();
  overlay.addEventListener('click', (e) => { if (e.target === overlay) cerrar(); });
  overlay.querySelector('.evidence-modal-close').addEventListener('click', cerrar);
  overlay.querySelector('.evidence-modal-download').addEventListener('click', () => {
    const nombreArchivo = url.split('/').pop() || `${label}.jpg`;
    descargarArchivo(url, nombreArchivo);
  });

  document.addEventListener('keydown', function onEsc(e) {
    if (e.key === 'Escape') {
      cerrar();
      document.removeEventListener('keydown', onEsc);
    }
  });
}

function closeEvidencePreview() {
  const existente = document.getElementById('evidencePreviewOverlay');
  if (existente) existente.remove();
}

async function descargarArchivo(url, nombreArchivo) {
  try {
    const resp = await fetch(url, { credentials: 'same-origin' });
    if (resp.redirected && resp.url.includes('/login')) {
      throw new Error('Sesión expirada. Vuelve a iniciar sesión.');
    }
    if (!resp.ok) {
      throw new Error(`Respuesta inválida (${resp.status})`);
    }

    const blob = await resp.blob();
    const objectUrl = URL.createObjectURL(blob);

    const enlaceDescarga = document.createElement('a');
    enlaceDescarga.href = objectUrl;
    enlaceDescarga.download = nombreArchivo;
    document.body.appendChild(enlaceDescarga);
    enlaceDescarga.click();
    document.body.removeChild(enlaceDescarga);
    URL.revokeObjectURL(objectUrl);
  } catch (err) {
    console.error('Error al descargar archivo:', err);
    alert(err.message || 'No se pudo descargar el archivo.');
  }
}

function shade(hex, percent) {
  const num = parseInt(hex.replace('#', ''), 16);
  const r   = Math.max(0, Math.min(255, (num >> 16) + percent));
  const g   = Math.max(0, Math.min(255, ((num >> 8) & 0x00FF) + percent));
  const b   = Math.max(0, Math.min(255, (num & 0x0000FF) + percent));
  return `#${((r << 16) | (g << 8) | b).toString(16).padStart(6, '0')}`;
}

function generatePdf(order) {
  const { jsPDF } = window.jspdf;
  const doc = new jsPDF({ unit: 'pt', format: 'letter' });
  const marginX = 48;
  let y = 56;

  doc.setFont('helvetica', 'bold');
  doc.setFontSize(18);
  doc.text('Resumen de orden de surtido', marginX, y);

  y += 26;
  doc.setFontSize(12);
  doc.setFont('helvetica', 'normal');
  doc.text(`Cliente: ${order.client}`, marginX, y);
  y += 16;
  doc.text(`Orden: #${order.id}      Referencia: ${order.reference}`, marginX, y);
  y += 16;
  if (order.date) {
    doc.text(`Fecha: ${formatDate(order.date)}`, marginX, y);
    y += 16;
  }
  const status = STATUS_DEFS[order.currentStatusIndex];
  doc.text(`Estado actual: ${status.label}`, marginX, y);

  y += 30;
  doc.setDrawColor(220, 224, 235);
  doc.line(marginX, y, 564, y);
  y += 22;

  doc.setFont('helvetica', 'bold');
  doc.setFontSize(13);
  doc.text('Estado del pedido', marginX, y);
  y += 18;
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(10.5);

  STATUS_DEFS.forEach(def => {
    const info = order.statusTimes[def.key];
    if (!info) return;
    doc.text(`${def.label}: ${info.time}  (${info.duration})`, marginX + 8, y);
    y += 14;
  });

  y += 16;
  doc.setFont('helvetica', 'bold');
  doc.setFontSize(13);
  doc.text('Paquetería', marginX, y);
  y += 18;
  doc.setFont('helvetica', 'normal');
  doc.setFontSize(10.5);
  doc.text(`Carrier: ${order.carrier}`, marginX, y);
  y += 14;
  doc.text(`Número de guía: ${order.trackingNumber}`, marginX, y);
  y += 14;
  doc.text(`Guías de paquetería: ${order.guiasPaqueteria?.length ? order.guiasPaqueteria.join(', ') : '—'}`, marginX, y);

  const pageH   = 792;
  const bottomM = 48;

  function checkPage() {
    if (y > pageH - bottomM) {
      doc.addPage();
      y = 56;
    }
  }

  y += 30;
  checkPage();
  doc.setDrawColor(220, 224, 235);
  doc.line(marginX, y, 564, y);
  y += 22;

  doc.setFont('helvetica', 'bold');
  doc.setFontSize(13);
  doc.text('Detalle de productos', marginX, y);
  y += 20;

  if (!order.items || order.items.length === 0) {
    doc.setFont('helvetica', 'normal');
    doc.setFontSize(10.5);
    doc.text('Sin productos registrados', marginX + 8, y);
  } else {
    order.items.forEach(item => {
      checkPage();
      doc.setFont('helvetica', 'bold');
      doc.setFontSize(11);
      doc.text(`SKU: ${item.sku || 'Sin SKU'}`, marginX + 8, y);
      y += 14;
      checkPage();

      doc.setFont('helvetica', 'normal');
      doc.setFontSize(10);
      const nombre = item.name || 'Sin descripción';
      const nombreLines = doc.splitTextToSize(nombre, 460);
      nombreLines.forEach(line => {
        checkPage();
        doc.text(line, marginX + 8, y);
        y += 13;
      });
      doc.text(`Cantidad: ${item.qty ?? 'Sin cantidad'}`, marginX + 8, y);
      y += 13;
      checkPage();

      doc.setFont('helvetica', 'italic');
      doc.setFontSize(9.5);
      if (!item.serials || item.serials.length === 0) {
        doc.text('Números de serie: Sin números de serie', marginX + 16, y);
        y += 13;
      } else {
        doc.setFont('helvetica', 'bold');
        doc.text(`Números de serie (${item.serials.length}):`, marginX + 16, y);
        y += 13;
        doc.setFont('helvetica', 'normal');

        const colW = 160;
        let col = 0;
        let rowY = y;
        item.serials.forEach(sn => {
          if (col === 0) checkPage();
          doc.text(String(sn), marginX + 16 + col * colW, rowY);
          col++;
          if (col === 3) { col = 0; rowY += 12; }
        });
        if (col > 0) rowY += 12;
        y = rowY;
      }

      y += 10;
    });
  }

  doc.save(`orden-surtido-${order.id}.pdf`);
}

async function generateExcel(order) {
  const etapas = STATUS_DEFS
    .map(def => ({ def, info: order.statusTimes[def.key] }))
    .filter(({ info }) => info)
    .map(({ def, info }) => ({
      label:        def.label,
      time:         info.time,
      duration:     info.duration,
      tiempoMuerto: info.tiempo_muerto || ''
    }));

  const payload = {
    id:        order.id,
    client:    order.client,
    reference: order.reference,
    date:      order.date ? formatDate(order.date) : '',
    status:    STATUS_DEFS[order.currentStatusIndex]?.label || '',
    stages:    etapas,
    carrier:         order.carrier,
    trackingNumber:  order.trackingNumber,
    guias:           order.guiasPaqueteria || [],
    items:     (order.items || []).map(it => ({
      sku:     it.sku,
      name:    it.name,
      qty:     it.qty,
      serials: it.serials || []
    }))
  };

  try {
    const resp = await fetch('/api/tracking/excel', {
      method:      'POST',
      credentials: 'same-origin',
      headers:     { 'Content-Type': 'application/json' },
      body:        JSON.stringify(payload)
    });

    const tipo = resp.headers.get('Content-Type') || '';
    if (!resp.ok || !tipo.includes('spreadsheetml')) {
      throw new Error(`Respuesta inválida del servidor (${resp.status})`);
    }

    const blob = await resp.blob();
    const url  = URL.createObjectURL(blob);
    const a    = document.createElement('a');
    a.href     = url;
    a.download = `orden-surtido-${order.id}.xlsx`;
    document.body.appendChild(a);
    a.click();
    a.remove();
    URL.revokeObjectURL(url);
  } catch (err) {
    console.error('Error al generar el Excel:', err);
    alert('No se pudo generar el Excel. Intenta de nuevo.');
  }
}

/* ============================================================
   EVENTOS Y FILTROS AVANZADOS
   ============================================================ */
const toggleFiltersBtn = document.getElementById('toggleFiltersBtn');
const filtersPanel = document.getElementById('filtersPanel');
if (toggleFiltersBtn && filtersPanel) {
    toggleFiltersBtn.addEventListener('click', () => {
        const isHidden = filtersPanel.style.display === 'none';
        filtersPanel.style.display = isHidden ? 'flex' : 'none';
    });
}

els.searchInput.addEventListener('input', e => runSearch(e.target.value, 1));
['almacenFilter', 'statusFilter', 'fechaInicioFilter', 'fechaFinFilter'].forEach(id => {
    const el = document.getElementById(id);
    if (el) el.addEventListener('change', () => runSearch(els.searchInput.value, 1));
});

els.searchInput.addEventListener('keydown', e => {
  if (e.key === 'Enter') {
    clearTimeout(searchTimer);
    runSearch(e.target.value, 1);
  }
});

els.clearSearch.addEventListener('click', () => {
  els.searchInput.value = '';
  document.getElementById('almacenFilter').value = '';
  document.getElementById('statusFilter').value = '';
  document.getElementById('fechaInicioFilter').value = '';
  document.getElementById('fechaFinFilter').value = '';
  els.searchInput.focus();
  runSearch('', 1);
});

els.prevPageBtn.addEventListener('click', () => {
    if (currentPage > 1) runSearch(els.searchInput.value, currentPage - 1);
});

els.nextPageBtn.addEventListener('click', () => {
    runSearch(els.searchInput.value, currentPage + 1);
});

const urlParams = new URLSearchParams(window.location.search);
const ordenParam = urlParams.get('orden');
if (ordenParam) {
  els.searchInput.value = ordenParam;
  runSearch(ordenParam);
} else {
  runSearch('', 1);
}

const closeWarningBtn = document.getElementById('closeWarningBtn');
if (closeWarningBtn) {
  closeWarningBtn.addEventListener('click', () => {
    document.getElementById('warningModal').hidden = true;
  });
}

function renderEmpaque(order) {
  document.getElementById('cajasCount').textContent = `${order.cajas.length} Contenedores`;
  const list = document.getElementById('empaqueList');
  list.innerHTML = '';

  order.cajas.forEach((caja) => {
    const row = document.createElement('div');
    row.className = 'item-row';
    
    const itemsHtml = caja.items.length > 0 
      ? caja.items.map(it => `
          <div style="display:flex; justify-content:space-between; margin-bottom: 6px; font-size: 13px; padding-bottom: 4px; border-bottom: 1px solid #f1f5f9;">
            <span style="color:var(--text-main); flex: 1;">${it.sku} <span style="color:var(--text-muted);">— ${it.descripcion}</span></span>
            <span style="color:var(--text-main); font-weight:600; margin-left: 12px;">×${it.cantidad}</span>
          </div>
        `).join('')
      : `<div class="text-muted small text-center py-2"><i class="bi bi-info-circle me-1"></i> Contenedor sin productos registrados</div>`;

    row.innerHTML = `
      <div class="item-row__head">
        <span class="item-row__sku" style="font-weight:700;">${caja.tipo} ${caja.numero_caja}</span>
        <span class="item-row__name">${caja.nombre_contenedor}</span>
        <span class="item-row__qty">${caja.items.length} SKUs</span>
        <span class="item-row__chevron">⌄</span>
      </div>
      <div class="item-row__serials" style="padding-top: 8px;">
        <div class="serials-inner" style="background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 6px; padding: 12px;">
          <span class="serials-label" style="margin-bottom: 8px; display:block; font-weight: 600;">Contenido:</span>
          
          <div style="max-height: 250px; overflow-y: auto; padding-right: 8px;">
            ${itemsHtml}
          </div>
          
        </div>
      </div>
    `;
    
    row.querySelector('.item-row__head').addEventListener('click', () => row.classList.toggle('open'));
    list.appendChild(row);
  });

  const toggle  = document.getElementById('empaqueToggle');
  const chevron = document.getElementById('empaqueChevron');
  toggle.onclick = () => {
    const collapsed = list.style.display === 'none';
    list.style.display = collapsed ? 'block' : 'none';
    chevron.classList.toggle('chevron--collapsed', !collapsed);
  };
}