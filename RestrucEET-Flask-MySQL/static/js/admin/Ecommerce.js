document.addEventListener('DOMContentLoaded', () => {
  const grid = document.getElementById('bGrid');
  const buscador = document.getElementById('bBuscador');
  const sinResultados = document.getElementById('bSinResultados');
  const btnPrev = document.getElementById('bBtnPrev');
  const btnNext = document.getElementById('bBtnNext');
  const infoPagina = document.getElementById('bPaginacionInfo');
  const storeItems = Array.from(document.querySelectorAll('.b-store-item'));

  if (!grid) return;

  const PAGE_SIZE = 12;
  let paginaActual = 1;
  let tiendaActiva = 'todos';

  const tarjetas = Array.from(grid.querySelectorAll('.b-card'));

  function coinciden() {
    const termino = buscador ? buscador.value.trim().toLowerCase() : '';
    return tarjetas.filter((card) => {
      const coincideTexto = !termino || card.textContent.toLowerCase().includes(termino);
      const coincideTienda = tiendaActiva === 'todos' || card.dataset.tienda === tiendaActiva;
      return coincideTexto && coincideTienda;
    });
  }

  function render() {
    const coincidencias = coinciden();
    const totalPaginas = Math.max(1, Math.ceil(coincidencias.length / PAGE_SIZE));

    if (paginaActual > totalPaginas) paginaActual = totalPaginas;
    if (paginaActual < 1) paginaActual = 1;

    const inicio = (paginaActual - 1) * PAGE_SIZE;
    const fin = inicio + PAGE_SIZE;
    const visibles = new Set(coincidencias.slice(inicio, fin));

    tarjetas.forEach((card) => {
      card.style.display = visibles.has(card) ? '' : 'none';
    });

    if (sinResultados) sinResultados.hidden = coincidencias.length !== 0;

    if (infoPagina) {
      infoPagina.textContent = coincidencias.length
        ? `Página ${paginaActual} de ${totalPaginas}`
        : 'Sin resultados';
    }

    if (btnPrev) btnPrev.disabled = paginaActual <= 1;
    if (btnNext) btnNext.disabled = paginaActual >= totalPaginas;
  }

  if (buscador) {
    buscador.addEventListener('input', () => {
      paginaActual = 1;
      render();
    });
  }

  storeItems.forEach((item) => {
    item.addEventListener('click', () => {
      storeItems.forEach((i) => i.classList.remove('is-active'));
      item.classList.add('is-active');
      tiendaActiva = item.dataset.tienda || 'todos';
      paginaActual = 1;
      render();
    });
  });

  if (btnPrev) btnPrev.addEventListener('click', () => { paginaActual -= 1; render(); });
  if (btnNext) btnNext.addEventListener('click', () => { paginaActual += 1; render(); });

  render();
});

/* ==========================================================================
   Lightbox de evidencias (vista de detalle)
   Listener aparte del de arriba: en la vista de detalle no existe #bGrid,
   así que el bloque de arriba termina temprano sin afectar a este.
   ========================================================================== */
document.addEventListener('DOMContentLoaded', () => {
  const lightbox = document.getElementById('bLightbox');
  if (!lightbox) return;

  const img = document.getElementById('bLightboxImg');
  const dlBtn = document.getElementById('bLightboxDownload');

  function abrir(src, nombreDescarga) {
    img.src = src;
    dlBtn.href = src;
    dlBtn.setAttribute('download', nombreDescarga || 'evidencia');
    lightbox.hidden = false;
    document.body.style.overflow = 'hidden';
  }

  function cerrar() {
    lightbox.hidden = true;
    img.src = '';
    document.body.style.overflow = '';
  }

  document.querySelectorAll('.b-evidencia--btn').forEach((btn) => {
    btn.addEventListener('click', () => {
      abrir(btn.dataset.src, btn.dataset.download);
    });
  });

  lightbox.querySelectorAll('[data-close]').forEach((el) => {
    el.addEventListener('click', cerrar);
  });

  document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape' && !lightbox.hidden) cerrar();
  });
});