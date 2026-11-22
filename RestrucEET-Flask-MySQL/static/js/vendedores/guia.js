function show(...els) { els.forEach(e => { if (e) e.hidden = false; }); }
function hide(...els) { els.forEach(e => { if (e) e.hidden = true; }); }

const STATUS_LABELS = {
  en_bodega:   '📦 En bodega',
  en_camino:   '🚚 En camino',
  entregado:   '📍 Entregado',
  incidencia:  '⚠️ Incidencia',
  cancelado:   '✕ Cancelado',
  desconocido: '❔ Desconocido',
};

function formatFecha(value) {
  if (!value || value === 'N/A' || value === 'Fecha no disponible') return '—';
  try {
    return new Date(value).toLocaleString('es-MX', {
      day: 'numeric', month: 'long', year: 'numeric',
      hour: '2-digit', minute: '2-digit'
    });
  } catch {
    return value;
  }
}

async function cargarGuia() {
  const params = new URLSearchParams(window.location.search);
  const guia  = params.get('guia');
  const orden = params.get('orden');

  const backLink = document.getElementById('backLink');
  if (orden) {
      // Usar window.APP_URLS.vendedores en lugar de "vendedores.html"
      const baseUrl = window.APP_URLS && window.APP_URLS.vendedores ? window.APP_URLS.vendedores : '/vendedores';
      backLink.href = `${baseUrl}?orden=${encodeURIComponent(orden)}`;
  }

  const loading  = document.getElementById('loadingState');
  const notFound = document.getElementById('notFound');
  const detail   = document.getElementById('guiaDetail');

  if (!guia) {
    hide(loading);
    show(notFound);
    return;
  }

  try {
    const res = await fetch(`/api/tracking/${encodeURIComponent(guia)}`, { credentials: 'same-origin' });
    const payload = await res.json();
    hide(loading);

    if (!res.ok || !payload.success) {
      document.getElementById('notFoundMsg').textContent = payload.message || 'No encontramos tracking para esta guía';
      show(notFound);
      return;
    }

    const data = payload.data || {};
    const statusKey = data.descriptionEvent || 'desconocido';

    document.getElementById('proveedorBadge').textContent = payload.proveedor || '—';
    document.getElementById('guiaNumero').textContent = `#${payload.TrackingNumber || guia}`;
    document.getElementById('guiaTitulo').textContent = STATUS_LABELS[statusKey] || statusKey;

    const pill = document.getElementById('guiaStatusPill');
    pill.className = `guia-status-pill guia-status-pill--${statusKey}`;
    pill.textContent = STATUS_LABELS[statusKey] || statusKey;

    const meta = document.getElementById('guiaMetaGrid');
    const items = [
      ['📅 Última actualización', formatFecha(data.dateLastEvent)],
    ];
    if (data.statusDetalle) items.push(['📋 Estatus detallado', data.statusDetalle]);

    meta.innerHTML = items.map(([label, value]) => `
      <div class="guia-meta-item">
        <span class="guia-meta-item__label">${label}</span>
        <span class="guia-meta-item__value">${value}</span>
      </div>
    `).join('');

    show(detail);

    // NUEVO: traer el contenido (cajas/pallets + productos) vinculado a esta guía
    cargarContenidoGuia(guia);
  } catch (err) {
    hide(loading);
    document.getElementById('notFoundMsg').textContent = 'Ocurrió un error al consultar el tracking';
    show(notFound);
    console.error('Error al cargar tracking de guía:', err);
  }
}

// NUEVO: pide y renderiza el contenido (cajas/pallets) vinculado a la guía
async function cargarContenidoGuia(guia) {
  const contenedor = document.getElementById('guiaContenido');
  if (!contenedor) return;

  contenedor.innerHTML = `<p style="color:var(--text-faint,#9aa1b5);font-size:13px;">Cargando contenido…</p>`;

  try {
    const res = await fetch(`/api/tracking/guia-contenido/${encodeURIComponent(guia)}`, { credentials: 'same-origin' });
    const payload = await res.json();

    if (!res.ok || !payload.success || !payload.cajas || payload.cajas.length === 0) {
      contenedor.innerHTML = `<p style="color:var(--text-faint,#9aa1b5);font-size:13px;">Sin contenido registrado para esta guía.</p>`;
      return;
    }

    contenedor.innerHTML = payload.cajas.map(caja => `
      <div class="guia-caja-block">
        <div class="guia-caja-block__head">${caja.tipo} ${caja.numero_caja}</div>
        <div class="guia-caja-block__items">
          ${caja.items.map(it => `
            <div class="guia-caja-block__item">
              <span>${it.sku} — ${it.descripcion}</span>
              <span>×${it.cantidad}</span>
            </div>
          `).join('')}
        </div>
      </div>
    `).join('');
  } catch (err) {
    console.error('Error al cargar contenido de la guía:', err);
    contenedor.innerHTML = `<p style="color:var(--text-faint,#9aa1b5);font-size:13px;">No se pudo cargar el contenido.</p>`;
  }
}

cargarGuia();