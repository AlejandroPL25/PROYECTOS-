function show(...els) { els.forEach(e => { if (e) e.hidden = false; }); }
function hide(...els) { els.forEach(e => { if (e) e.hidden = true; }); }

function formatFecha(value) {
  if (!value) return '—';
  try {
    return new Date(value).toLocaleString('es-MX', {
      day: 'numeric', month: 'long', year: 'numeric',
      hour: '2-digit', minute: '2-digit'
    });
  } catch {
    return value;
  }
}

function metaItem(icon, label, value) {
  return `
    <div class="incidencia-meta-item">
      <span class="incidencia-meta-item__label">${icon} ${label}</span>
      <span class="incidencia-meta-item__value">${value}</span>
    </div>
  `;
}

function renderIncidenciaOrden(data) {
  document.getElementById('incTipo').textContent = data.tipo || 'Incidencia de orden';
  document.getElementById('incDescripcion').textContent = data.descripcion || 'Sin descripción';

  const meta = document.getElementById('incMetaGrid');
  meta.innerHTML = [
    metaItem('📅', 'Fecha', formatFecha(data.created_at)),
    metaItem('🧑‍🏭', 'Área responsable', data.area_responsable || '—'),
    metaItem('👤', 'Operador', (data.operador && data.operador.trim()) || '—'),
    metaItem('#', 'Orden', data.order_id ?? '—'),
  ].join('');
}

function renderIncidenciaEnvio(data) {
  document.getElementById('incTipo').textContent = 'Incidencia de envío';
  document.getElementById('incDescripcion').textContent = data.descripcion || 'Sin descripción';

  const meta = document.getElementById('incMetaGrid');
  const archivo = data.ruta_archivo
    ? `<a class="incidencia-file-link" href="${data.ruta_archivo}" target="_blank" rel="noopener">📎 Ver archivo</a>`
    : '—';

  meta.innerHTML = [
    metaItem('📅', 'Fecha', formatFecha(data.created_at)),
    metaItem('#', 'Orden', data.order_id ?? '—'),
    metaItem('📎', 'Archivo adjunto', archivo),
  ].join('');
}

async function cargarIncidencia() {
  const params = new URLSearchParams(window.location.search);
  const origen = params.get('origen');
  const id     = params.get('id');
  const orden  = params.get('orden');

  const backLink = document.getElementById('backLink');
  if (orden) backLink.href = `${window.APP_URLS.vendedores}?orden=${encodeURIComponent(orden)}`;

  const loading  = document.getElementById('loadingState');
  const notFound = document.getElementById('notFound');
  const detail   = document.getElementById('incidentDetail');

  if (!origen || !id) {
    hide(loading);
    show(notFound);
    return;
  }

  try {
    const res = await fetch(`/api/tracking/incidencia?origen=${encodeURIComponent(origen)}&id=${encodeURIComponent(id)}`, { credentials: 'same-origin' });
    hide(loading);

    if (!res.ok) {
      show(notFound);
      return;
    }

    const data = await res.json();

    const badge = document.getElementById('incOrigenBadge');
    if (origen === 'orden') {
      badge.textContent = '📄 Incidencia de orden';
      badge.classList.remove('incidencia-origen-badge--envio');
    } else {
      badge.textContent = '🚚 Incidencia de envío';
      badge.classList.add('incidencia-origen-badge--envio');
    }

    document.getElementById('incId').textContent = `ID #${data.id ?? data.order_id}`;

    if (origen === 'orden') {
      renderIncidenciaOrden(data);
    } else {
      renderIncidenciaEnvio(data);
    }

    show(detail);
  } catch (err) {
    hide(loading);
    show(notFound);
    console.error('Error al cargar incidencia:', err);
  }
}

cargarIncidencia();