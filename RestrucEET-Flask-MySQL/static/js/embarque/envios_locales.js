// Variables Globales
let paginaActual = 1;
const REGISTROS_POR_PAGINA = 20;
let datosGlobalesCache = [];

let ordenAEditar = null;
let htmlOpcionesChofer = '<option value="" selected disabled>Seleccione al chofer en turno...</option>';

// Sistema de Toasts Personalizados
function showToast(message, type = 'success') {
    const container = document.getElementById('toastContainer');
    const toast = document.createElement('div');
    toast.className = `toast-custom ${type}`;
    
    let iconClass = 'bi-info-circle-fill';
    if(type === 'success') iconClass = 'bi-check-circle-fill';
    if(type === 'error') iconClass = 'bi-x-circle-fill';
    if(type === 'warning') iconClass = 'bi-exclamation-triangle-fill';
    
    toast.innerHTML = `
        <i class="bi ${iconClass} toast-icon"></i>
        <div class="d-flex flex-column">
            <strong class="text-dark small text-uppercase letter-spacing-1 opacity-75">${type === 'success' ? 'Éxito' : type === 'error' ? 'Error' : 'Aviso'}</strong>
            <span class="text-dark fw-medium">${message}</span>
        </div>
    `;
    container.appendChild(toast);
    
    requestAnimationFrame(() => { setTimeout(() => toast.classList.add('show'), 10); });
    
    setTimeout(() => {
        toast.classList.remove('show');
        setTimeout(() => toast.remove(), 400); 
    }, 4000);
}

function renderSkeletonRows(count) {
    let html = '';
    for(let i=0; i<count; i++) {
        html += `
        <tr>
            <td><div class="skeleton-box" style="width: 90px; height: 16px;"></div><br><div class="skeleton-box mt-1" style="width: 60px; height: 12px;"></div></td>
            <td><div class="skeleton-box" style="width: 70px; height: 24px; border-radius: 4px;"></div></td>
            <td><div class="skeleton-box" style="width: 140px; height: 18px;"></div></td>
            <td>
                <div class="d-flex align-items-center">
                    <div class="skeleton-box me-2" style="width: 36px; height: 36px; border-radius: 8px;"></div>
                    <div><div class="skeleton-box" style="width: 60px; height: 14px;"></div><br><div class="skeleton-box mt-1" style="width: 40px; height: 10px;"></div></div>
                </div>
            </td>
            <td><div class="skeleton-box" style="width: 120px; height: 16px;"></div><br><div class="skeleton-box mt-1" style="width: 80px; height: 12px;"></div></td>
            <td><div class="skeleton-box" style="width: 80px; height: 24px; border-radius: 12px;"></div></td>
            <td class="text-center"><div class="skeleton-box" style="width: 80px; height: 30px; border-radius: 15px;"></div></td>
        </tr>`;
    }
    return html;
}

document.addEventListener('DOMContentLoaded', () => {
    // Buscador
    const buscadorRutas = document.getElementById('buscadorRutas');
    let timeoutBuscador = null;
    if(buscadorRutas) {
        buscadorRutas.addEventListener('input', () => {
            clearTimeout(timeoutBuscador);
            timeoutBuscador = setTimeout(() => {
                paginaActual = 1;
                renderizarTabla(true);
            }, 400);
        });
    }

    cargarEnviosLocales(false);
    cargarChoferesParaModal();
    inicializarModalEdicion();

    // Refresco silencioso cada 15 segundos
    setInterval(() => cargarEnviosLocales(true), 15000); 
});

function cargarChoferesParaModal() {
    fetch('/admin/api/obtener_operadores')
        .then(response => response.json())
        .then(data => {
            data.forEach(op => { htmlOpcionesChofer += `<option value="${op.id}">${op.nombre} ${op.apellido}</option>`; });
            const selectChofer = document.querySelector('.select-chofer');
            if(selectChofer) selectChofer.innerHTML = htmlOpcionesChofer;
        })
        .catch(error => console.error("Error al cargar operadores:", error));
}

async function cargarEnviosLocales(silencioso = false) {
    const tbody = document.getElementById('tabla-registros');
    if (!silencioso && datosGlobalesCache.length === 0) {
        tbody.innerHTML = renderSkeletonRows(7);
    }

    try {
        const response = await fetch('/admin/api/envios_locales_data'); 
        if (!response.ok) throw new Error(`HTTP error! status: ${response.status}`);
        
        const result = await response.json();
        if (result.status === 'success') {
            const rawData = result.data || [];
            const mapaAgrupado = new Map();
            
            // 1. Juntamos temporalmente los camiones que pertenecen al mismo pedido
            rawData.forEach(envio => {
                if (!mapaAgrupado.has(envio.orden_surtido)) {
                    mapaAgrupado.set(envio.orden_surtido, []);
                }
                mapaAgrupado.get(envio.orden_surtido).push(envio);
            });
            
            let procesados = [];
            
            mapaAgrupado.forEach((listaEnvios) => {
                // Verificamos si TODOS los camiones de este pedido ya marcaron "Entregado"
                const todosEntregados = listaEnvios.every(e => (e.estado || '').toLowerCase() === 'entregado');
                
                if (todosEntregados) {
                    // AGRUPAR: Hacemos una sola fila maestra y empacamos a los choferes
                    let envioAgrupado = { ...listaEnvios[0] };
                    envioAgrupado.operadores = listaEnvios.map(e => ({
                        chofer_nombre: e.chofer_nombre,
                        unidad: e.unidad,
                        auxiliares: e.auxiliares
                    }));
                    procesados.push(envioAgrupado);
                } else {
                    // SEPARAR: Aún hay alguien en ruta, mantenemos filas separadas
                    listaEnvios.forEach(e => {
                        let envioIndividual = { ...e };
                        envioIndividual.operadores = [{
                            chofer_nombre: e.chofer_nombre,
                            unidad: e.unidad,
                            auxiliares: e.auxiliares
                        }];
                        procesados.push(envioIndividual);
                    });
                }
            });
            
            // Guardamos la versión procesada y la dibujamos
            datosGlobalesCache = procesados;
            renderizarTabla(!silencioso);
        }
    } catch (error) {
        console.error("Hubo un problema al cargar los envíos:", error);
        if (!silencioso) {
            tbody.innerHTML = `<tr><td colspan="7" class="text-center text-danger py-5 fw-bold"><i class="bi bi-exclamation-triangle fs-3 d-block mb-2"></i>Error al cargar los datos. Revisa tu conexión.</td></tr>`;
        }
    }
}

function renderizarTabla(conAnimacion = false) {
    const tbody = document.getElementById('tabla-registros');
    const buscador = document.getElementById('buscadorRutas');
    const terminoBusqueda = buscador ? buscador.value.toLowerCase().trim() : '';
    
    if (datosGlobalesCache.length === 0) {
        tbody.innerHTML = `
            <tr class="row-animate">
                <td colspan="7" class="text-center" style="padding-top: 10vh; padding-bottom: 10vh;">
                    <div class="p-4 my-4 d-flex flex-column align-items-center justify-content-center">
                        <div class="bg-primary bg-opacity-10 text-primary rounded-circle d-flex align-items-center justify-content-center mb-4" style="width: 100px; height: 100px;">
                            <i class="bi bi-truck" style="font-size: 3rem;"></i>
                        </div>
                        <h3 class="fw-bold text-dark mb-1">No hay rutas locales activas</h3>
                        <p class="text-muted">Aún no hay despachos registrados para ruta local.</p>
                    </div>
                </td>
            </tr>`;
        renderizarPaginacion(0, 1);
        return;
    }

    // BUSCADOR INTELIGENTE: Ahora lee dentro del grupo de choferes
    let datosFiltrados = datosGlobalesCache.filter(p => {
        if (!terminoBusqueda) return true;
        
        let coincideBase = Object.values(p).some(valor => {
            if (valor !== null && valor !== undefined && typeof valor !== 'object') {
                return valor.toString().toLowerCase().includes(terminoBusqueda);
            }
            return false;
        });

        if (!coincideBase && p.operadores) {
            coincideBase = p.operadores.some(op => Object.values(op).some(v => v && v.toString().toLowerCase().includes(terminoBusqueda)));
        }
        return coincideBase;
    });

    if (datosFiltrados.length === 0 && terminoBusqueda !== '') {
        tbody.innerHTML = `
            <tr>
                <td colspan="7" class="text-center" style="padding-top: 5vh; padding-bottom: 5vh;">
                    <div class="d-flex flex-column align-items-center justify-content-center">
                        <i class="bi bi-search text-muted opacity-50 mb-3" style="font-size: 2.5rem;"></i>
                        <h5 class="fw-bold text-dark">No se encontraron resultados</h5>
                        <p class="text-muted small">No hay despachos que coincidan con "<b>${terminoBusqueda}</b>"</p>
                    </div>
                </td>
            </tr>`;
        renderizarPaginacion(0, 1);
        return;
    }

    const totalPedidos = datosFiltrados.length;
    const totalPaginas = Math.max(1, Math.ceil(totalPedidos / REGISTROS_POR_PAGINA));
    if (paginaActual > totalPaginas) paginaActual = totalPaginas;
    if (paginaActual < 1) paginaActual = 1;

    const inicio = (paginaActual - 1) * REGISTROS_POR_PAGINA;
    const fin = inicio + REGISTROS_POR_PAGINA;
    const datosPagina = datosFiltrados.slice(inicio, fin);

    renderizarPaginacion(totalPedidos, totalPaginas);
    tbody.innerHTML = '';

    datosPagina.forEach((envio, index) => {
        const tr = document.createElement('tr');
        tr.className = `fila-ruta ${conAnimacion ? 'row-animate' : ''}`;
        if(conAnimacion) tr.style.animationDelay = `${index * 0.04}s`;
        tr.dataset.ordenSurtido = envio.orden_surtido;

        const limpiarNombreUnidad = (texto) => texto ? texto.replace(/_/g, ' ').replace(/\b\w/g, l => l.toUpperCase()) : '';

        // --- CONSTRUCCIÓN VISUAL DE LOS CHOFERES ---
        let operadoresHtml = '';
        
        if (envio.operadores && envio.operadores.length > 1) {
            // Diseño para MÚLTIPLES choferes (Cápsula superpuesta)
            const extraCount = envio.operadores.length - 1;
            let dropdownItems = '';
            
            envio.operadores.forEach((op, i) => {
                const unidadLimpia = limpiarNombreUnidad(op.unidad);
                const auxTxt = op.auxiliares ? `<span class="badge bg-secondary bg-opacity-10 text-secondary ms-2 border border-secondary border-opacity-25">Aux: ${op.auxiliares}</span>` : '';
                dropdownItems += `
                    <div class="dropdown-item px-4 py-3 ${i > 0 ? 'border-top border-secondary border-opacity-10' : ''} hover-lift" style="white-space: normal;">
                        <div class="fw-bold text-dark mb-1"><i class="bi bi-person-check-fill text-success me-2"></i>${op.chofer_nombre}</div>
                        <div class="small text-muted"><i class="bi bi-truck me-2"></i>${unidadLimpia} ${auxTxt}</div>
                    </div>`;
            });

            operadoresHtml = `
                <div class="dropdown">
                    <div class="d-inline-flex align-items-center bg-white border border-secondary border-opacity-25 rounded-pill p-1 pe-3 shadow-sm hover-lift" style="cursor: pointer; transition: all 0.2s;" data-bs-toggle="dropdown">
                        <!-- Avatares circulares superpuestos -->
                        <div class="d-flex align-items-center me-2">
                            <div class="bg-primary text-white rounded-circle d-flex align-items-center justify-content-center border border-2 border-white shadow-sm" style="width: 32px; height: 32px; z-index: 3;">
                                <i class="bi bi-person-fill"></i>
                            </div>
                            <div class="bg-info text-white rounded-circle d-flex align-items-center justify-content-center border border-2 border-white shadow-sm" style="width: 32px; height: 32px; margin-left: -12px; z-index: 2;">
                                <i class="bi bi-truck"></i>
                            </div>
                            <div class="bg-secondary text-white rounded-circle d-flex align-items-center justify-content-center border border-2 border-white shadow-sm fw-bold" style="width: 32px; height: 32px; margin-left: -12px; z-index: 1; font-size: 0.75rem;">
                                +${extraCount}
                            </div>
                        </div>
                        <!-- Texto de la cápsula -->
                        <div class="d-flex flex-column lh-1 ms-1">
                            <span class="fw-bold text-dark mb-1" style="font-size: 0.85rem;">Equipo (${envio.operadores.length})</span>
                            <span class="text-primary fw-bold" style="font-size: 0.7rem;"><i class="bi bi-hand-index-thumb me-1"></i>Ver detalles</span>
                        </div>
                    </div>
                    
                    <!-- Tarjeta Flotante (Dropdown) -->
                    <div class="dropdown-menu shadow-lg border-0 rounded-4 p-0 mt-2" style="min-width: 300px; z-index: 1050;">
                        <div class="bg-primary bg-opacity-10 p-3 rounded-top-4 border-bottom border-primary border-opacity-25">
                            <h6 class="mb-0 fw-bold text-primary"><i class="bi bi-diagram-3 me-2"></i>Flota asignada a la orden</h6>
                        </div>
                        <div style="max-height: 250px; overflow-y: auto;" class="scroll-smooth py-1">
                            ${dropdownItems}
                        </div>
                    </div>
                </div>`;
        } else {
            // Diseño para UN SOLO chofer (Estándar limpio)
            const op = envio.operadores ? envio.operadores[0] : { chofer_nombre: 'Sin asignar', unidad: '' };
            const unidadLimpia = limpiarNombreUnidad(op.unidad);
            const auxTxt = op.auxiliares ? `<span class="ms-1 fw-bold opacity-75">| Aux: ${op.auxiliares}</span>` : '';
            
            operadoresHtml = `
                <div class="d-flex flex-column justify-content-center">
                    <div class="fw-bold text-primary mb-1"><i class="bi bi-person-badge me-1"></i> ${op.chofer_nombre}</div>
                    <div class="small text-muted"><i class="bi bi-truck me-1"></i> ${unidadLimpia} ${auxTxt}</div>
                </div>`;
        }

        const formato = (envio.formato_envio || 'Sin empaque').toLowerCase();
        let iconBgClass = 'bg-secondary bg-opacity-10 text-secondary'; 
        let iconClass = 'bi-box';

        if (formato.includes('pallet') && formato.includes('caja')) {
            iconBgClass = 'bg-danger bg-opacity-10 text-danger'; iconClass = 'bi-boxes'; 
        } else if (formato.includes('pallet')) {
            iconBgClass = 'bg-warning bg-opacity-10 text-warning'; iconClass = 'bi-layers'; 
        } else if (formato.includes('caja')) {
            iconBgClass = 'bg-info bg-opacity-10 text-info'; iconClass = 'bi-box-seam'; 
        }

        const estatusCrudo = envio.estado ? envio.estado.toLowerCase() : '';
        let badgeEstado = '';
        if (estatusCrudo === 'entregado') {
            tr.classList.add('fila-entregada');
            badgeEstado = `<span class="badge bg-success bg-opacity-10 text-success rounded-pill border border-success border-opacity-25 px-3 py-2 shadow-sm"><i class="bi bi-check-circle me-1"></i> Entregado</span>`;
        } else if (estatusCrudo === 'enviado') {
            tr.classList.add('fila-enviada');
            badgeEstado = `<span class="badge bg-primary bg-opacity-10 text-primary rounded-pill border border-primary border-opacity-25 px-3 py-2 shadow-sm"><i class="bi bi-truck me-1"></i> Enviado</span>`;
        } else {
            tr.classList.add('fila-pendiente');
            badgeEstado = `<span class="badge bg-warning bg-opacity-10 text-warning rounded-pill border border-warning border-opacity-25 px-3 py-2 shadow-sm"><i class="bi bi-clock me-1"></i> Pendiente</span>`;
        }

        const estaEnProceso = ['pendiente', 'en curso', 'surtido parcial', 'empaque', 'empacando', 'surtiendo'].includes(estatusCrudo);

        tr.innerHTML = `
            <td>
                <div class="fw-bold text-dark mb-1 lh-1"><i class="bi bi-calendar-event text-primary opacity-75 me-1"></i> ${envio.fecha}</div>
                <div class="small text-secondary fw-semibold mt-1"><i class="bi bi-clock opacity-50 me-1"></i> ${envio.hora}</div>
            </td>
            <td>
                <span class="font-monospace fw-bold text-dark bg-light px-2 py-1 rounded border shadow-sm">
                    ${envio.factura || 'S/N'}
                </span>
            </td>
            <td>
                <div class="fw-semibold text-dark text-truncate" style="max-width: 180px;" title="${envio.cliente}">${envio.cliente}</div>
            </td>
            <td>
                <div class="d-flex align-items-center btn-ver-empaque rounded-3 p-1 transition-all hover-lift" 
                     style="cursor: pointer;" data-orden="${envio.orden_surtido}" data-en-proceso="${estaEnProceso}">
                    <div class="bulto-icon ${iconBgClass} me-3 shadow-sm"><i class="${iconClass} fs-5"></i></div>
                    <div class="lh-sm text-start">
                        <strong class="d-block m-0 text-dark" style="font-size: 0.95rem;">${envio.formato_envio || 'N/A'}</strong>
                        <small class="text-primary fw-semibold" style="font-size: 0.75rem;"><i class="bi bi-search me-1"></i>Ver contenido</small>
                    </div>
                </div>
            </td>
            <td>
                ${operadoresHtml}
            </td>
            <td>${badgeEstado}</td>
            <td class="text-center">
                <div class="d-flex justify-content-center gap-2">
                    <button type="button" class="btn btn-sm btn-outline-success rounded-circle fw-bold btn-hover-scale d-flex align-items-center justify-content-center" style="width: 32px; height: 32px;" onclick="verEvidenciaEntrega(${envio.orden_surtido})" title="Ver Entrega">
                        <i class="bi bi-box-seam-fill"></i>
                    </button>
                    <button type="button" class="btn btn-sm btn-outline-warning rounded-circle fw-bold btn-hover-scale d-flex align-items-center justify-content-center" style="width: 32px; height: 32px;" onclick="verIncidencias(${envio.orden_surtido})" title="Ver Incidencias">
                        <i class="bi bi-exclamation-triangle-fill"></i>
                    </button>
                    <button type="button" class="btn btn-sm btn-outline-primary rounded-circle fw-bold btn-hover-scale d-flex align-items-center justify-content-center" style="width: 32px; height: 32px;"
                        data-bs-toggle="modal" 
                        data-bs-target="#modalAccion"
                        data-orden="${envio.orden_surtido}"
                        title="Corregir Paquetería">
                        <i class="bi bi-pencil-square"></i>
                    </button>
                </div>
            </td>
        `;
        tbody.appendChild(tr);
    });
}

function renderizarPaginacion(totalPedidos, totalPaginas) {
    const infoEl = document.getElementById('paginacionInfo');
    const controlesEl = document.getElementById('paginacionControles');
    if (!infoEl || !controlesEl) return;

    if (totalPedidos === 0) {
        infoEl.innerHTML = '<i class="bi bi-bar-chart-fill text-muted opacity-50"></i> Mostrando 0 de 0 registros';
    } else {
        const inicio = (paginaActual - 1) * REGISTROS_POR_PAGINA + 1;
        const fin = Math.min(paginaActual * REGISTROS_POR_PAGINA, totalPedidos);
        infoEl.innerHTML = `<i class="bi bi-bar-chart-fill text-primary"></i> Mostrando <strong class="text-dark">${inicio}-${fin}</strong> de <strong class="text-dark">${totalPedidos}</strong> registros`;
    }

    controlesEl.innerHTML = '';
    const crearBoton = (etiquetaHtml, pagina, deshabilitado, activo) => {
        const li = document.createElement('li');
        li.className = `page-item ${deshabilitado ? 'disabled' : ''} ${activo ? 'active' : ''}`;
        const a = document.createElement('a');
        a.className = 'page-link shadow-sm';
        a.href = '#';
        a.innerHTML = etiquetaHtml;
        if (!deshabilitado && !activo) {
            a.addEventListener('click', (e) => {
                e.preventDefault();
                paginaActual = pagina;
                renderizarTabla(true); 
            });
        }
        li.appendChild(a);
        return li;
    };

    controlesEl.appendChild(crearBoton('<i class="bi bi-chevron-left"></i>', paginaActual - 1, paginaActual === 1, false));
    const ventana = 2; 
    for (let i = 1; i <= totalPaginas; i++) {
        if (i === 1 || i === totalPaginas || Math.abs(i - paginaActual) <= ventana) {
            controlesEl.appendChild(crearBoton(i, i, false, i === paginaActual));
        } else if (i === paginaActual - ventana - 1 || i === paginaActual + ventana + 1) {
            const li = document.createElement('li');
            li.className = 'page-item disabled';
            li.innerHTML = `<span class="page-link border-0 bg-transparent">&hellip;</span>`;
            controlesEl.appendChild(li);
        }
    }
    controlesEl.appendChild(crearBoton('<i class="bi bi-chevron-right"></i>', paginaActual + 1, paginaActual === totalPaginas, false));
}

function inicializarModalEdicion() {
    const modalAccionElement = document.getElementById('modalAccion');
    const selectPaqueteria = document.getElementById('selectPaqueteria');
    const divOpcionesLocales = document.getElementById('divOpcionesLocales');
    const divOpcionesOtro = document.getElementById('divOpcionesOtro');
    const btnConfirmarEnvio = document.getElementById('btnConfirmarEnvio');

    if (modalAccionElement) {
        modalAccionElement.addEventListener('show.bs.modal', function (event) {
            const button = event.relatedTarget;
            ordenAEditar = button.getAttribute('data-orden');
            document.getElementById('lblOrdenesAsignar').innerHTML = `<span class="badge bg-warning bg-gradient text-dark fs-6 shadow-sm border border-warning px-3 py-2 rounded-pill"><i class="bi bi-tag-fill me-1 opacity-75"></i>#${ordenAEditar}</span>`;
            
            selectPaqueteria.value = "";
            selectPaqueteria.dispatchEvent(new Event('change'));
            const selectChofer = document.querySelector('.select-chofer');
            const selectUnidad = document.querySelector('.select-unidad');
            const inputOtroNombre = document.getElementById('inputOtroNombre');
            const inputOtroGuia = document.getElementById('inputOtroGuia');
            
            if(selectChofer) selectChofer.value = "";
            if(selectUnidad) selectUnidad.value = "";
            if(inputOtroNombre) inputOtroNombre.value = "";
            if(inputOtroGuia) inputOtroGuia.value = "";
        });
    }

    if (selectPaqueteria) {
        selectPaqueteria.addEventListener('change', function() {
            if (this.value === 'local') {
                if(divOpcionesOtro) divOpcionesOtro.classList.add('d-none');
                if(divOpcionesLocales) divOpcionesLocales.classList.remove('d-none');
            } else if (this.value === 'otro') {
                if(divOpcionesOtro) divOpcionesOtro.classList.remove('d-none');
                if(divOpcionesLocales) divOpcionesLocales.classList.add('d-none');
            } else {
                if(divOpcionesLocales) divOpcionesLocales.classList.add('d-none');
                if(divOpcionesOtro) divOpcionesOtro.classList.add('d-none');
            }
        });
    }

    if (btnConfirmarEnvio) {
        btnConfirmarEnvio.addEventListener('click', function() {
            const opcion = selectPaqueteria.value;
            let unidadesLocalesData = []; 
            const otroNombre = document.getElementById('inputOtroNombre') ? document.getElementById('inputOtroNombre').value.trim() : null;
            const otroGuia = document.getElementById('inputOtroGuia') ? document.getElementById('inputOtroGuia').value.trim() : null;

            if (!opcion) { showToast("Seleccione una opción de envío.", "warning"); return; }
            if (opcion === 'local') {
                const chofer = document.querySelector('.select-chofer').value;
                const unidad = document.querySelector('.select-unidad').value;
                if (!chofer || !unidad) { showToast("Seleccione un operador y una unidad.", "warning"); return; }
                unidadesLocalesData.push({ chofer: chofer, unidad: unidad });
            } 
            else if (opcion === 'otro') {
                if (!otroNombre || !otroGuia) { showToast("Ingrese el nombre de la paquetería y el número de guía.", "warning"); return; }
            }

            const btnTextoOriginal = btnConfirmarEnvio.innerHTML;
            btnConfirmarEnvio.innerHTML = '<span class="spinner-border spinner-border-sm me-2" role="status" aria-hidden="true"></span> Guardando...';
            btnConfirmarEnvio.disabled = true;

            const payload = {
                orden_surtido: ordenAEditar, paqueteria: opcion, paqueteria_nombre: opcion === 'otro' ? otroNombre : null, 
                guia_rastreo: opcion === 'otro' ? otroGuia : null, unidades_locales: unidadesLocalesData
            };

            fetch('/admin/api/editar_asignacion_envio', {
                method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(payload)
            })
            .then(response => response.json())
            .then(data => {
                if (data.status === 'success') {
                    showToast("Asignación corregida exitosamente.", "success");
                    bootstrap.Modal.getInstance(modalAccionElement).hide();
                    cargarEnviosLocales(false); 
                } else {
                    showToast("Error al guardar: " + data.message, "error");
                }
            })
            .catch(error => { console.error('Error:', error); showToast("Error de conexión al intentar guardar.", "error"); })
            .finally(() => { btnConfirmarEnvio.innerHTML = btnTextoOriginal; btnConfirmarEnvio.disabled = false; });
        });
    }
}


function verEvidenciaEntrega(ordenSurtido) {
    const modal = bootstrap.Modal.getOrCreateInstance(document.getElementById('modalEvidenciaEntrega'));
    
    document.getElementById('entregaSpan').textContent = `(Factura: ${ordenSurtido})`; 
    document.getElementById('loadingEntrega').classList.remove('d-none');
    document.getElementById('contenidoEntrega').classList.add('d-none');
    
    const galeria = document.getElementById('contenedorEntregaFotos');
    galeria.innerHTML = '';
    
    modal.show();

    fetch(`/admin/api/evidencia_entrega/${ordenSurtido}`)
        .then(res => {
            if (!res.ok) throw new Error("Fallo en el servidor");
            return res.json();
        })
        .then(data => {
            document.getElementById('loadingEntrega').classList.add('d-none');
            document.getElementById('contenidoEntrega').classList.remove('d-none');

            if (data.status === 'success') {
                document.getElementById('txtPersonaRecibe').textContent = data.recibido_por || 'No se registró nombre';
                
                let hayFotos = false;
                const formatearRuta = (rutaBD) => '/admin/' + rutaBD.replace(/\\/g, '/');

                if (data.datos && data.datos.length > 0) {
                    data.datos.forEach(reg => {
                        if (reg.ruta_archivo && reg.ruta_archivo.trim() !== "") {
                            hayFotos = true;
                            const urlCompleta = formatearRuta(reg.ruta_archivo);
                            const tituloFoto = reg.tipo ? reg.tipo.replace(/_/g, ' ') : 'Comprobante';
                            
                            galeria.innerHTML += `
                                <div class="col-6 col-md-4 form-slide-down">
                                    <div class="bg-white p-2 rounded-4 border shadow-sm h-100 d-flex flex-column align-items-center justify-content-center hover-lift transition-all">
                                        <h6 class="fw-bold text-secondary mb-2 text-uppercase small text-center w-100 border-bottom pb-1">${tituloFoto}</h6>
                                        <a href="${urlCompleta}" target="_blank" title="Abrir imagen completa" class="w-100 text-center">
                                            <img src="${urlCompleta}" class="img-fluid rounded mb-2" alt="${tituloFoto}" style="height: 150px; object-fit: cover; width: 100%;">
                                        </a>
                                        <small class="text-muted fw-bold mt-auto"><i class="bi bi-clock me-1"></i> ${reg.fecha}</small>
                                    </div>
                                </div>
                            `;
                        }
                    });
                }

                if (!hayFotos) {
                    galeria.innerHTML = `
                        <div class="col-12">
                            <div class="text-muted p-4 border border-dashed rounded-3 w-100 bg-light bg-opacity-50 text-center">
                                <i class="bi bi-camera fs-1 d-block opacity-50 mb-2"></i>
                                <small class="fw-semibold">No se encontraron comprobantes gráficos registrados.</small>
                            </div>
                        </div>
                    `;
                }
            } else {
                showToast("Error al cargar comprobantes: " + data.message, "error");
                modal.hide();
            }
        })
        .catch(error => {
            console.error("Error Fetch:", error);
            showToast("Error de conexión al cargar la evidencia de entrega.", "error");
            modal.hide();
        });
}

function verIncidencias(ordenSurtido) {
    const modal = bootstrap.Modal.getOrCreateInstance(document.getElementById('modalIncidencias'));
    
    document.getElementById('incidenciaSpan').textContent = `(Factura: ${ordenSurtido})`;
    document.getElementById('loadingIncidencias').classList.remove('d-none');
    document.getElementById('contenidoIncidencias').classList.add('d-none');
    
    const galeria = document.getElementById('contenedorIncidenciasFotos');
    const mensajes = document.getElementById('listaIncidenciasMensajes');
    galeria.innerHTML = ''; 
    mensajes.innerHTML = '';
    
    modal.show();

    fetch(`/admin/api/incidencias_orden/${ordenSurtido}`)
        .then(res => res.json())
        .then(data => {
            document.getElementById('loadingIncidencias').classList.add('d-none');
            document.getElementById('contenidoIncidencias').classList.remove('d-none');

            if (data.status === 'success') {
                let hayFotos = false; 
                let hayMensajes = false;
                const formatearRuta = (rutaBD) => '/admin/' + rutaBD.replace(/\\/g, '/');

                if (data.datos && data.datos.length > 0) {
                    data.datos.forEach(reg => {
                        // Procesar Fotos de Incidencia
                        if (reg.ruta_archivo && reg.ruta_archivo.trim() !== "") {
                            hayFotos = true;
                            const urlCompleta = formatearRuta(reg.ruta_archivo);
                            galeria.innerHTML += `
                                <div class="col-6 col-md-4 form-slide-down">
                                    <div class="bg-white p-2 rounded-4 border shadow-sm h-100 d-flex flex-column align-items-center justify-content-center hover-lift transition-all">
                                        <a href="${urlCompleta}" target="_blank" title="Abrir imagen completa" class="w-100 text-center">
                                            <img src="${urlCompleta}" class="img-fluid rounded mb-2" alt="Incidencia" style="height: 150px; object-fit: cover; width: 100%;">
                                        </a>
                                        <small class="text-muted fw-bold mt-auto"><i class="bi bi-clock me-1"></i> ${reg.fecha}</small>
                                    </div>
                                </div>
                            `;
                        }
                        
                        // Procesar Comentarios de Incidencia
                        if (reg.descripcion && reg.descripcion.trim() !== "") {
                            hayMensajes = true;
                            mensajes.innerHTML += `
                                <div class="p-3 border-start border-4 border-warning bg-white shadow-sm rounded-3 form-slide-down">
                                    <div class="d-flex align-items-center mb-2">
                                        <i class="bi bi-clock-history text-warning me-2"></i>
                                        <small class="text-muted fw-bold">${reg.fecha}</small>
                                    </div>
                                    <span class="text-dark d-block ps-4">${reg.descripcion}</span>
                                </div>
                            `;
                        }
                    });
                }

                if (!hayFotos) {
                    galeria.innerHTML = `
                        <div class="col-12">
                            <div class="text-muted p-4 border border-dashed rounded-3 w-100 bg-light bg-opacity-50 text-center">
                                <i class="bi bi-camera fs-1 d-block opacity-50 mb-2"></i>
                                <small class="fw-semibold">No se adjuntaron fotografías.</small>
                            </div>
                        </div>`;
                }
                
                if (!hayMensajes) {
                    mensajes.innerHTML = `
                        <div class="text-muted p-4 border border-dashed rounded-3 w-100 bg-light bg-opacity-50 text-center">
                            <i class="bi bi-chat-square-text fs-1 d-block opacity-50 mb-2"></i>
                            <small class="fw-semibold">No se agregaron comentarios de incidencia.</small>
                        </div>`;
                }
            }
        }).catch(err => {
            console.error(err);
            showToast("Error al cargar las incidencias.", "error");
            modal.hide();
        });
}

document.addEventListener('click', function(e) {
    const btnEmpaque = e.target.closest('.btn-ver-empaque');
    if (!btnEmpaque) return;
    const ordenSurtido = btnEmpaque.getAttribute('data-orden');
    const enProceso = btnEmpaque.getAttribute('data-en-proceso') === 'true';
    
    const leyenda = document.getElementById('leyendaEmpaqueEnProceso');
    if (leyenda) {
        if (enProceso) {
            leyenda.classList.remove('d-none');
            leyenda.classList.add('d-flex');
        } else {
            leyenda.classList.add('d-none');
            leyenda.classList.remove('d-flex');
        }
    }

    const modalEl = document.getElementById('modalContenidoEmpaque');
    const modal = bootstrap.Modal.getOrCreateInstance(modalEl);
    
    document.getElementById('empaqueOrdenTitulo').innerHTML = `<i class="bi bi-tag-fill text-primary me-1"></i>#${ordenSurtido}`;
    const contenedor = document.getElementById('contenedorCajasModal');
    
    contenedor.innerHTML = `
        <div class="text-center py-5 text-muted d-flex flex-column align-items-center">
            <div class="spinner-border text-primary border-2 mb-3" role="status" style="width: 3rem; height: 3rem;"></div>
            <p class="mb-0 fw-bold text-dark fs-5">Consultando escáner de almacén...</p>
            <span class="small opacity-50 mt-1">Obteniendo SKUs</span>
        </div>`;
    modal.show();

    fetch(`/admin/api/contenido_empaque/${ordenSurtido}`)
        .then(response => response.json())
        .then(data => {
            if (data.status !== 'success' || !data.cajas || data.cajas.length === 0) {
                contenedor.innerHTML = `
                    <div class="alert alert-warning border-warning shadow-sm mb-0">
                        <i class="bi bi-exclamation-triangle me-2"></i> No se encontró información de empaque para esta orden.
                    </div>`;
                return;
            }

            contenedor.innerHTML = '';
            const padres = data.cajas.filter(c => c.parent_bulto_id === null);
            const hijos = data.cajas.filter(c => c.parent_bulto_id !== null);

            const renderizarItems = (items) => {
                return items && items.length > 0 
                    ? items.map(it => `
                        <li class="list-group-item d-flex justify-content-between align-items-start px-3 py-2 border-0 bg-transparent">
                            <div class="ms-2 me-auto">
                                <div class="fw-bold text-dark small">${it.sku}</div>
                                <span class="text-muted" style="font-size: 0.75rem;">${it.descripcion}</span>
                            </div>
                            <span class="badge bg-secondary rounded-pill">×${it.cantidad}</span>
                        </li>
                    `).join('')
                    : `<li class="list-group-item text-muted small px-3 py-3 bg-transparent border-0 text-center">
                        <i class="bi bi-info-circle me-1"></i> Sin productos sueltos
                    </li>`;
            };

            const renderizarHijo = (caja) => {
                const colorTheme = caja.tipo.toLowerCase() === 'pallet' ? 'warning' : 'info';
                const iconTheme = caja.tipo.toLowerCase() === 'pallet' ? 'bi-layers' : 'bi-box-seam';
                const guiaBadge = caja.guia_asignada ? `<span class="badge bg-secondary ms-3"><i class="bi bi-upc-scan me-1"></i>${caja.guia_asignada}</span>` : '';
                return `
                    <div class="card border-${colorTheme} border-opacity-50 shadow-sm mb-3">
                        <div class="card-header bg-${colorTheme} bg-opacity-10 text-dark fw-bold d-flex align-items-center py-2 border-bottom-0" 
                            data-bs-toggle="collapse" data-bs-target="#collapseCaja${caja.id_caja}" style="cursor: pointer;" title="Clic para expandir/contraer">
                            <i class="bi ${iconTheme} text-${colorTheme} me-2 fs-5"></i>
                            <div class="d-flex flex-column justify-content-center">
                                <span class="d-block lh-1 text-uppercase small text-muted">${caja.tipo} ${caja.numero_caja}</span>
                                <div class="d-flex align-items-center mt-1">
                                    <span class="fs-6 lh-1 d-block">${caja.nombre_contenedor}</span>
                                    ${guiaBadge}
                                </div>
                            </div>
                            <div class="ms-auto d-flex align-items-center">
                                <span class="badge bg-${colorTheme} text-dark me-2">${caja.items.length} SKUs</span>
                                <i class="bi bi-chevron-down text-muted small"></i>
                            </div>
                        </div>
                        <div class="collapse" id="collapseCaja${caja.id_caja}">
                            <ul class="list-group list-group-flush bg-white">${renderizarItems(caja.items)}</ul>
                        </div>
                    </div>`;
            };

            padres.forEach((padre) => {
                const isPallet = padre.tipo.toLowerCase() === 'pallet';
                const colorTheme = isPallet ? 'warning' : 'info';
                const iconTheme = isPallet ? 'bi-layers' : 'bi-box-seam';
                const guiaBadge = padre.guia_asignada ? `<span class="badge bg-secondary mt-1"><i class="bi bi-upc-scan me-1"></i>${padre.guia_asignada}</span>` : '';
                const misHijos = hijos.filter(h => h.parent_bulto_id === padre.id_caja);
                let contenedorHijosHtml = '';

                if (misHijos.length > 0) {
                    const htmlHijos = misHijos.map(hijo => renderizarHijo(hijo)).join('');
                    contenedorHijosHtml = `
                        <div class="card-body bg-light border-top border-${colorTheme} border-opacity-25 p-3 rounded-bottom">
                            <h6 class="fw-bold text-secondary mb-3 small text-uppercase">
                                <i class="bi bi-diagram-3 me-1"></i> Caja interna del ${padre.tipo} ${padre.numero_caja} (${misHijos.length} contenedores)
                            </h6>
                            ${htmlHijos}
                        </div>`;
                }

                contenedor.innerHTML += `
                    <div class="card border-${colorTheme} border-opacity-50 shadow mb-4">
                        <div class="card-header bg-${colorTheme} bg-opacity-25 text-dark fw-bold d-flex align-items-center py-3 border-bottom-0"
                            data-bs-toggle="collapse" data-bs-target="#collapsePadre${padre.id_caja}" style="cursor: pointer;" title="Clic para expandir/contraer">
                            <i class="bi ${iconTheme} text-${colorTheme} me-2 fs-4"></i>
                            <div class="d-flex flex-column justify-content-center">
                                <span class="d-block lh-1 text-uppercase small fw-bold text-muted mb-1">${padre.tipo} ${padre.numero_caja}</span>
                                <span class="fs-5 lh-1 d-block">${padre.nombre_contenedor}</span>
                                ${guiaBadge}
                            </div>
                            <div class="ms-auto text-end d-flex align-items-center">
                                <span class="badge bg-${colorTheme} text-dark fs-6 shadow-sm me-3">${padre.items.length} SKUs Sueltos</span>
                                <i class="bi bi-chevron-down fs-5 text-secondary"></i>
                            </div>
                        </div>
                        <div class="collapse" id="collapsePadre${padre.id_caja}">
                            <ul class="list-group list-group-flush bg-white">${renderizarItems(padre.items)}</ul>
                            ${contenedorHijosHtml}
                        </div>
                    </div>`;
            });

            const hijosHuerfanos = hijos.filter(h => !padres.some(p => p.id_caja === h.parent_bulto_id));
            hijosHuerfanos.forEach(huerfano => contenedor.innerHTML += renderizarHijo(huerfano));
        })
        .catch(error => {
            console.error("Error cargando empaque:", error);
            contenedor.innerHTML = `<div class="alert alert-danger shadow-sm mb-0"><i class="bi bi-x-circle me-2"></i> Error al conectar con el servidor.</div>`;
        });
});
