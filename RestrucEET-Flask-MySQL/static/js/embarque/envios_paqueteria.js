// Variables Globales Paginacion
let paginaActual = 1;
const REGISTROS_POR_PAGINA = 20;
let datosGlobalesCache = [];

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
            <td><div class="skeleton-box" style="width: 90px; height: 20px;"></div></td>
            <td><div class="skeleton-box" style="width: 120px; height: 20px;"></div></td>
            <td><div class="skeleton-box" style="width: 130px; height: 18px;"></div></td>
            <td>
                <div class="d-flex align-items-center">
                    <div class="skeleton-box me-2" style="width: 36px; height: 36px; border-radius: 8px;"></div>
                    <div><div class="skeleton-box" style="width: 60px; height: 14px;"></div><br><div class="skeleton-box mt-1" style="width: 40px; height: 10px;"></div></div>
                </div>
            </td>
            <td><div class="skeleton-box" style="width: 80px; height: 24px; border-radius: 12px;"></div></td>
            <td class="text-center"><div class="skeleton-box" style="width: 60px; height: 30px; border-radius: 15px;"></div></td>
        </tr>`;
    }
    return html;
}

document.addEventListener('DOMContentLoaded', () => {

    // Buscador
    const buscadorPaqueterias = document.getElementById('buscadorPaqueterias');
    let timeoutBuscador = null;
    if(buscadorPaqueterias) {
        buscadorPaqueterias.addEventListener('input', () => {
            clearTimeout(timeoutBuscador);
            timeoutBuscador = setTimeout(() => {
                paginaActual = 1;
                renderizarTabla(true);
            }, 400);
        });
    }

    cargarEnviosPaqueterias();
    cargarChoferesParaModal();
    inicializarModalEdicion();
});


let ordenAEditar = null;
let htmlOpcionesChofer = '<option value="" selected disabled>Seleccione al chofer en turno...</option>';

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


async function cargarEnviosPaqueterias() {
    const tbody = document.getElementById('tabla-registros-paqueteria');
    tbody.innerHTML = renderSkeletonRows(7);

    try {
        const response = await fetch('/admin/api/envios_paqueterias_data'); 
        if (!response.ok) throw new Error(`HTTP error! status: ${response.status}`);
        
        const result = await response.json();

        if (result.status === 'success') {
            datosGlobalesCache = result.data || [];
            renderizarTabla(true);
            refrescarTrackingEnSegundoPlano();
        }
    } catch (error) {
        console.error("Hubo un problema al cargar los envíos:", error);
        tbody.innerHTML = `<tr><td colspan="8" class="text-center text-danger py-5 fw-bold"><i class="bi bi-exclamation-triangle fs-3 d-block mb-2"></i>Error al cargar los datos. Revisa tu conexión.</td></tr>`;
    }
}

function renderizarTabla(conAnimacion = false) {
    const tbody = document.getElementById('tabla-registros-paqueteria');
    const buscador = document.getElementById('buscadorPaqueterias');
    const terminoBusqueda = buscador ? buscador.value.toLowerCase().trim() : '';
    
    if (datosGlobalesCache.length === 0) {
        tbody.innerHTML = `
            <tr class="row-animate">
                <td colspan="8" class="text-center" style="padding-top: 10vh; padding-bottom: 10vh;">
                    <div class="p-4 my-4 d-flex flex-column align-items-center justify-content-center">
                        <div class="bg-primary bg-opacity-10 text-primary rounded-circle d-flex align-items-center justify-content-center mb-4" style="width: 100px; height: 100px;">
                            <i class="bi bi-box-seam" style="font-size: 3rem;"></i>
                        </div>
                        <h3 class="fw-bold text-dark mb-1">No hay envíos registrados</h3>
                        <p class="text-muted">Aún no hay registros de salidas por paquetería.</p>
                    </div>
                </td>
            </tr>`;
        renderizarPaginacion(0, 1);
        return;
    }

    let datosFiltrados = datosGlobalesCache.filter(p => {
        if (!terminoBusqueda) return true;
        return Object.values(p).some(valor => {
            if (valor !== null && valor !== undefined) {
                return valor.toString().toLowerCase().includes(terminoBusqueda);
            }
            return false;
        });
    });

    if (datosFiltrados.length === 0 && terminoBusqueda !== '') {
        tbody.innerHTML = `
            <tr>
                <td colspan="8" class="text-center" style="padding-top: 5vh; padding-bottom: 5vh;">
                    <div class="d-flex flex-column align-items-center justify-content-center">
                        <i class="bi bi-search text-muted opacity-50 mb-3" style="font-size: 2.5rem;"></i>
                        <h5 class="fw-bold text-dark">No se encontraron resultados</h5>
                        <p class="text-muted small">No hay registros que coincidan con "<b>${terminoBusqueda}</b>"</p>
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
        tr.className = `fila-paqueteria ${conAnimacion ? 'row-animate' : ''}`;
        if(conAnimacion) tr.style.animationDelay = `${index * 0.04}s`;
        tr.dataset.ordenSurtido = envio.orden_surtido;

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
        if (estatusCrudo === 'entregado') tr.classList.add('fila-entregada');
        else if (estatusCrudo === 'enviado') tr.classList.add('fila-enviada');
        else tr.classList.add('fila-pendiente');

        const badgeEstado = construirBadgeEstado(envio.estado);

        let guiasHtml = '<div class="small text-muted fw-bold opacity-75">Sin Guía</div>';

        if (envio.guia) {
            const listaGuias = envio.guia.split(',');
            let botonOriginalGuias = '';

            if (listaGuias.length === 1) {
                const guiaLimpia = listaGuias[0].trim();
                botonOriginalGuias = `
                <div class="d-flex align-items-center mb-1">
                    <div class="fw-bold text-info" style="font-size: 0.9rem; font-family: monospace;">
                        <i class="bi bi-upc-scan me-1"></i> ${guiaLimpia}
                    </div>
                    <button class="btn btn-sm btn-link text-secondary p-0 ms-2 hover-lift" 
                            onclick="copiarAlPortapapeles('${guiaLimpia}')" title="Copiar guía">
                        <i class="bi bi-clipboard"></i>
                    </button>
                </div>`;
            } else {
                const itemsDropdown = listaGuias.map(g => {
                    const guiaLimpia = g.trim();
                    return `
                    <li>
                        <div class="dropdown-item d-flex justify-content-between align-items-center py-2">
                            <span class="fw-bold text-info me-3" style="font-size: 0.85rem; font-family: monospace;">
                                <i class="bi bi-upc-scan me-1"></i> ${guiaLimpia}
                            </span>
                            <button class="btn btn-sm btn-outline-secondary p-1 hover-lift" 
                                    onclick="copiarAlPortapapeles('${guiaLimpia}')">
                                <i class="bi bi-clipboard"></i>
                            </button>
                        </div>
                    </li>`;
                }).join('');

                botonOriginalGuias = `
                <div class="dropdown">
                    <button class="btn btn-sm btn-outline-info dropdown-toggle fw-bold w-100 text-start d-flex justify-content-between align-items-center shadow-sm rounded-3" type="button" data-bs-toggle="dropdown">
                        <span><i class="bi bi-collection me-1"></i> Ver Guías (${listaGuias.length})</span>
                    </button>
                    <ul class="dropdown-menu shadow border-0" style="max-height: 250px; overflow-y: auto;">
                        ${itemsDropdown}
                    </ul>
                </div>`;
            }

            const paqueteriaLower = (envio.paqueteria || '').toLowerCase();

            if (paqueteriaLower.includes('estafeta')) {
                if (envio.guias_asignadas) {
                    guiasHtml = `
                    <div class="d-flex flex-column gap-2">
                        ${botonOriginalGuias}
                        <button type="button" class="btn btn-sm btn-link text-primary p-0 text-start opacity-75" style="font-size: 0.75rem; text-decoration: none;" onclick="abrirModalAsignarGuias('${envio.orden_surtido}', '${envio.guia}')">
                            <i class="bi bi-pencil-square me-1"></i>Editar asignación de cajas
                        </button>
                    </div>`;
                } else {
                    guiasHtml = `
                    <div class="d-flex flex-column gap-1">
                        <button type="button" class="btn btn-sm btn-primary fw-bold shadow-sm w-100 rounded-3 btn-hover-scale" 
                                onclick="abrirModalAsignarGuias('${envio.orden_surtido}', '${envio.guia}')">
                            <i class="bi bi-diagram-3 me-1"></i> Asignar a Cajas
                        </button>
                        <small class="text-danger fw-semibold text-center mt-1" style="font-size: 0.75rem;">
                            <i class="bi bi-exclamation-circle me-1"></i>Falta asignar cajas
                        </small>
                    </div>`;
                }
            } else {
                guiasHtml = botonOriginalGuias;
            }
        }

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
                <div class="fw-bold text-dark mb-1 text-uppercase d-flex align-items-center">
                    <i class="bi bi-box-fill text-secondary opacity-50 me-2"></i> ${envio.paqueteria}
                </div>
            </td>
            <td>
                <div class="d-flex flex-column">
                    ${guiasHtml}
                </div>
            </td>
            <td>
                <div class="fw-semibold text-dark text-truncate" style="max-width: 180px;" title="${envio.cliente}">${envio.cliente}</div>
            </td>
            <td>
                <div class="d-flex align-items-center btn-ver-empaque rounded-3 p-1 transition-all hover-lift" 
                     style="cursor: pointer;" data-orden="${envio.orden_surtido}">
                    <div class="bulto-icon ${iconBgClass} me-3 shadow-sm"><i class="${iconClass} fs-5"></i></div>
                    <div class="lh-sm text-start">
                        <strong class="d-block m-0 text-dark" style="font-size: 0.95rem;">${envio.formato_envio || 'N/A'}</strong>
                        <small class="text-primary fw-semibold" style="font-size: 0.75rem;"><i class="bi bi-search me-1"></i>Contenido</small>
                    </div>
                </div>
            </td>
            <td class="celda-estado">${badgeEstado}</td>
            <td class="text-center">
                <div class="d-flex justify-content-center gap-2">
                    <button type="button" class="btn btn-sm btn-outline-info rounded-circle fw-bold btn-hover-scale d-flex align-items-center justify-content-center" style="width: 32px; height: 32px;" onclick="verEvidenciaEmpaque(${envio.orden_surtido})" title="Ver Fotos Antes y Después">
                        <i class="bi bi-images"></i>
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

function construirBadgeEstado(estado) {
    if (estado === 'Entregado') {
        return `<span class="badge bg-success bg-opacity-10 text-success rounded-pill border border-success border-opacity-25 px-3 py-2 shadow-sm"><i class="bi bi-check-circle me-1"></i> Entregado</span>`;
    } else if (estado === 'Enviado') {
        return `<span class="badge bg-primary bg-opacity-10 text-primary rounded-pill border border-primary border-opacity-25 px-3 py-2 shadow-sm"><i class="bi bi-truck me-1"></i> Enviado</span>`;
    }
    return `<span class="badge bg-warning bg-opacity-10 text-warning rounded-pill border border-warning border-opacity-25 px-3 py-2 shadow-sm"><i class="bi bi-clock me-1"></i> Pendiente</span>`;
}


async function refrescarTrackingEnSegundoPlano() {
    try {
        const response = await fetch('/admin/api/envios_paqueterias_refrescar_tracking', { method: 'POST' });
        if (!response.ok) return;

        const result = await response.json();
        if (result.status !== 'success' || !result.cambios || result.cambios.length === 0) return;

        result.cambios.forEach(cambio => {
            const fila = document.querySelector(`.fila-paqueteria[data-orden-surtido="${cambio.orden_surtido}"]`);
            if (!fila) return;
            const celdaEstado = fila.querySelector('.celda-estado');
            if (celdaEstado) celdaEstado.innerHTML = construirBadgeEstado(cambio.estado);
            
            // Actualizar caché global
            const itemCache = datosGlobalesCache.find(d => d.orden_surtido == cambio.orden_surtido);
            if(itemCache) itemCache.estado = cambio.estado;
            
            // Actualizar clase de fondo
            fila.classList.remove('fila-entregada', 'fila-enviada', 'fila-pendiente');
            const estatusCrudo = cambio.estado.toLowerCase();
            if (estatusCrudo === 'entregado') fila.classList.add('fila-entregada');
            else if (estatusCrudo === 'enviado') fila.classList.add('fila-enviada');
            else fila.classList.add('fila-pendiente');
        });
    } catch (error) {
        console.error("No se pudo refrescar el tracking de paqueterías:", error);
    }
}

function copiarAlPortapapeles(texto) {
    navigator.clipboard.writeText(texto).then(() => {
        showToast(`Guía ${texto} copiada al portapapeles`, "success");
    }).catch(err => {
        showToast('Error al copiar al portapapeles', "error");
    });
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
                    cargarEnviosPaqueterias(); 
                } else {
                    showToast("Error al guardar: " + data.message, "error");
                }
            })
            .catch(error => { console.error('Error:', error); showToast("Error de conexión al intentar guardar.", "error"); })
            .finally(() => { btnConfirmarEnvio.innerHTML = btnTextoOriginal; btnConfirmarEnvio.disabled = false; });
        });
    }
}


function verEvidenciaEmpaque(ordenSurtido) {
    const modal = bootstrap.Modal.getOrCreateInstance(document.getElementById('modalEvidenciaEmpaque'));
    
    document.getElementById('empaqueSpan').textContent = `(Orden: #${ordenSurtido})`; 
    document.getElementById('loadingEmpaque').classList.remove('d-none');
    document.getElementById('contenidoEmpaque').classList.add('d-none');
    
    const contenedorAntes = document.getElementById("contenedorAntes");
    const contenedorDespues = document.getElementById("contenedorDespues");

    contenedorAntes.innerHTML = '';
    contenedorDespues.innerHTML = '';

    modal.show();

    fetch(`/admin/api/evidencias_empaque/${ordenSurtido}`)
        .then(res => {
            if (!res.ok) throw new Error("Fallo en el servidor");
            return res.json();
        })
        .then(data => {
            document.getElementById('loadingEmpaque').classList.add('d-none');
            document.getElementById('contenidoEmpaque').classList.remove('d-none');

            const formatearRuta = (rutaBD) => '/admin/' + rutaBD.replace(/\\/g, '/');

            // Función para dibujar los arreglos de imágenes
            const renderizarImagenes = (arrayImagenes, contenedor) => {
                if (arrayImagenes && arrayImagenes.length > 0) {
                    let htmlFotos = '';
                    arrayImagenes.forEach(ruta => {
                        const urlCompleta = formatearRuta(ruta);
                        htmlFotos += `
                            <div class="col-6 col-md-4">
                                <div class="bg-white p-2 rounded-4 border shadow-sm h-100 d-flex align-items-center justify-content-center hover-lift transition-all">
                                    <a href="${urlCompleta}" target="_blank" title="Abrir imagen completa">
                                        <img src="${urlCompleta}" class="img-fluid rounded" alt="Evidencia" style="object-fit: cover; height: 150px; width: 100%;">
                                    </a>
                                </div>
                            </div>
                        `;
                    });
                    contenedor.innerHTML = htmlFotos;
                } else {
                    contenedor.innerHTML = `
                        <div class="col-12">
                            <div class="text-muted p-4 border border-dashed rounded-3 w-100 bg-light bg-opacity-50 text-center">
                                <i class="bi bi-image-alt fs-1 d-block opacity-50 mb-2"></i>
                                <small class="fw-semibold">Sin fotografías registradas en esta fase</small>
                            </div>
                        </div>
                    `;
                }
            };

            // Dibujamos las listas exactas que nos mandó Python
            renderizarImagenes(data.antes, contenedorAntes);
            renderizarImagenes(data.despues, contenedorDespues);
        })
        .catch(error => {
            console.error("Error Fetch:", error);
            document.getElementById('loadingEmpaque').classList.add('d-none');
            document.getElementById('contenidoEmpaque').classList.remove('d-none');
            
            const errorHtml = `<div class="col-12"><div class="alert alert-danger shadow-sm"><i class="bi bi-x-circle me-2"></i>Error al cargar evidencias.</div></div>`;
            contenedorAntes.innerHTML = errorHtml;
            contenedorDespues.innerHTML = errorHtml;
        });
}


document.addEventListener('click', function(e) {
    const btnEmpaque = e.target.closest('.btn-ver-empaque');
    if (!btnEmpaque) return;
    const ordenSurtido = btnEmpaque.getAttribute('data-orden');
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


function abrirModalAsignarGuias(ordenSurtido, guiasString) {
    const modal = bootstrap.Modal.getOrCreateInstance(document.getElementById('modalAsignarGuias'));
    const contenedor = document.getElementById('contenedorAsignacionCajas');
    const listaGuias = guiasString.split(',').map(g => g.trim());
    
    document.getElementById('tituloAsignarGuia').textContent = `(Orden #${ordenSurtido})`;
    
    contenedor.innerHTML = `
        <div class="text-center py-4 text-muted">
            <div class="spinner-border text-primary mb-2" role="status"></div>
            <p class="mb-0 fw-semibold">Consultando contenedores de la orden...</p>
        </div>`;
        
    modal.show();

    fetch(`/admin/api/contenido_empaque/${ordenSurtido}`)
        .then(response => response.json())
        .then(data => {
            if (data.status !== 'success' || !data.cajas || data.cajas.length === 0) {
                contenedor.innerHTML = `<div class="alert alert-warning border-warning shadow-sm"><i class="bi bi-exclamation-triangle me-2"></i> No se encontraron cajas/pallets registrados.</div>`;
                return;
            }

            const contenedoresPrincipales = data.cajas.filter(caja => caja.parent_bulto_id === null);

            if (contenedoresPrincipales.length === 0) {
                 contenedor.innerHTML = `<div class="alert alert-info shadow-sm"><i class="bi bi-info-circle me-2"></i> Toda la mercancía está anidada, no hay contenedores principales.</div>`;
                return;
            }

            let html = '<form id="formGuiasCajas">';
            contenedoresPrincipales.forEach(caja => {
                const isPallet = caja.tipo.toLowerCase() === 'pallet';
                const colorTheme = isPallet ? 'warning' : 'info';
                const iconTheme = isPallet ? 'bi-layers' : 'bi-box-seam';
                
                let opcionesGuias = '<option value="">Selecciona una guía...</option>';
                listaGuias.forEach(guia => {
                    const isSelected = (caja.guia_asignada === guia) ? 'selected' : '';
                    opcionesGuias += `<option value="${guia}" ${isSelected}>${guia}</option>`;
                });

                html += `
                    <div class="card border-${colorTheme} border-opacity-50 shadow-sm mb-3 hover-lift">
                        <div class="card-body d-flex flex-wrap justify-content-between align-items-center p-3">
                            <div class="mb-2 mb-md-0 d-flex flex-column">
                                <span class="badge bg-${colorTheme} bg-opacity-25 text-dark border border-${colorTheme} border-opacity-50 mb-2 align-self-start">${caja.tipo} ${caja.numero_caja}</span>
                                <h6 class="mb-1 fw-bold text-dark"><i class="bi ${iconTheme} text-${colorTheme} me-2"></i>${caja.nombre_contenedor}</h6>
                                <small class="text-muted">Contenedor Principal</small>
                            </div>
                            <div style="min-width: 250px;">
                                <label class="small fw-bold text-secondary mb-1">Guía Asignada:</label>
                                <select class="form-select border-primary shadow-sm select-guia-caja" data-caja-id="${caja.id_caja}">
                                    ${opcionesGuias}
                                </select>
                            </div>
                        </div>
                    </div>`;
            });
            html += '</form>';
            contenedor.innerHTML = html;

            const selects = document.querySelectorAll('.select-guia-caja');
            selects.forEach(select => select.addEventListener('change', actualizarGuiasDisponibles));
            actualizarGuiasDisponibles();

            const btnGuardar = document.getElementById('btnGuardarAsignacionGuias');
            btnGuardar.onclick = () => guardarAsignacionCajas(ordenSurtido);
        })
        .catch(error => {
            console.error("Error al cargar cajas:", error);
            contenedor.innerHTML = `<div class="alert alert-danger"><i class="bi bi-x-circle me-2"></i>Error al consultar el servidor.</div>`;
        });
}

function actualizarGuiasDisponibles() {
    const selects = document.querySelectorAll('.select-guia-caja');
    const guiasSeleccionadas = Array.from(selects).map(s => s.value).filter(v => v !== "");

    selects.forEach(select => {
        const opciones = select.querySelectorAll('option');
        opciones.forEach(opcion => {
            if (opcion.value === "") return;
            opcion.disabled = (guiasSeleccionadas.includes(opcion.value) && select.value !== opcion.value);
        });
    });
}

function guardarAsignacionCajas(ordenSurtido) {
    const selects = document.querySelectorAll('.select-guia-caja');
    const asignaciones = [];
    
    selects.forEach(select => {
        const idCaja = select.getAttribute('data-caja-id');
        const guiaSeleccionada = select.value;
        if (guiaSeleccionada) asignaciones.push({ id_caja: idCaja, guia: guiaSeleccionada });
    });

    if (asignaciones.length === 0) { showToast("Selecciona al menos una guía para alguna caja.", "warning"); return; }

    const guiasSeleccionadas = asignaciones.map(a => a.guia);
    const hayDuplicados = new Set(guiasSeleccionadas).size !== guiasSeleccionadas.length;
    if (hayDuplicados) { showToast("No puedes asignar la misma guía a más de un contenedor.", "warning"); return; }

    const btn = document.getElementById('btnGuardarAsignacionGuias');
    const btnText = btn.innerHTML;
    
    btn.innerHTML = '<span class="spinner-border spinner-border-sm me-2"></span> Guardando...';
    btn.disabled = true;

    fetch('/admin/api/guardar_guias_cajas', {
        method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ orden_surtido: ordenSurtido, asignaciones: asignaciones })
    })
    .then(res => res.json())
    .then(data => {
        if (data.status === 'success') {
            showToast("Asignación de guías guardada exitosamente.", "success");
            bootstrap.Modal.getInstance(document.getElementById('modalAsignarGuias')).hide();
            cargarEnviosPaqueterias(); 
        } else {
            showToast("Error al guardar: " + data.message, "error");
        }
    })
    .catch(err => showToast("Error de conexión.", "error"))
    .finally(() => { btn.innerHTML = btnText; btn.disabled = false; });
}
