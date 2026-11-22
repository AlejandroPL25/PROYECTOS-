// ESTADO GLOBAL Y MEMORIA TEMPORAL
let ordenesAsignadas = {};
let ordenesSeleccionadas = new Map();

// Paginación
let paginaActual = 1;
const PEDIDOS_POR_PAGINA = 20;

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
    
    // Animar entrada
    requestAnimationFrame(() => {
        setTimeout(() => toast.classList.add('show'), 10);
    });
    
    // Auto remover
    setTimeout(() => {
        toast.classList.remove('show');
        setTimeout(() => toast.remove(), 400); // Esperar que termine la animación
    }, 4000);
}

// Generador de Skeleton Loader para la tabla
function renderSkeletonRows(count) {
    let html = '';
    for(let i=0; i<count; i++) {
        html += `
        <tr>
            <td class="text-center"><div class="skeleton-box" style="width: 20px; height: 20px;"></div></td>
            <td><div class="skeleton-box" style="width: 140px; height: 20px;"></div><br><div class="skeleton-box mt-1" style="width: 80px; height: 12px;"></div></td>
            <td><div class="skeleton-box" style="width: 70px; height: 24px; border-radius: 4px;"></div></td>
            <td><div class="skeleton-box" style="width: 70px; height: 24px; border-radius: 4px;"></div></td>
            <td>
                <div class="d-flex align-items-center">
                    <div class="skeleton-box me-2" style="width: 42px; height: 42px; border-radius: 12px;"></div>
                    <div><div class="skeleton-box" style="width: 60px; height: 14px;"></div><br><div class="skeleton-box mt-1" style="width: 40px; height: 10px;"></div></div>
                </div>
            </td>
            <td><div class="skeleton-box" style="width: 130px; height: 18px;"></div></td>
            <td><div class="skeleton-box" style="width: 90px; height: 18px;"></div></td>
            <td class="text-center"><div class="skeleton-box" style="width: 35px; height: 30px; border-radius: 15px;"></div></td>
        </tr>`;
    }
    return html;
}

function actualizarPedidos(esBusqueda = false, silencioso = false) {
    const tbody = document.querySelector('#tablaPedidos tbody');
    
    // Si la tabla está vacía o es una búsqueda, mostrar skeleton para dar feedback visual
    if (tbody.innerHTML === '' || esBusqueda) {
        tbody.innerHTML = renderSkeletonRows(7);
    }

    fetch(window.API_LOGISTICA_URL)
        .then(response => {
            if (!response.ok) throw new Error('Error en la respuesta del servidor');
            return response.json();
        })
        .then(data => {
            const buscadorPedidos = document.getElementById('buscadorPedidos');
            const terminoBusqueda = buscadorPedidos ? buscadorPedidos.value.toLowerCase().trim() : '';
            
            tbody.innerHTML = ''; 
            
            if(data.length === 0) {
                tbody.innerHTML = `
                    <tr class="row-animate">
                        <td colspan="8" class="text-center" style="padding-top: 10vh; padding-bottom: 10vh;">
                            <div class="p-4 my-4 d-flex flex-column align-items-center justify-content-center">
                                <div class="bg-primary bg-opacity-10 text-primary rounded-circle d-flex align-items-center justify-content-center mb-4" style="width: 100px; height: 100px;">
                                    <i class="bi bi-box2-heart" style="font-size: 3rem;"></i>
                                </div>
                                <h3 class="fw-bold text-dark mb-1">No hay pedidos pendientes</h3>
                                <p class="text-muted">Todos los pedidos han sido procesados o no hay información nueva.</p>
                            </div>
                        </td>
                    </tr>`;
                renderizarPaginacion(0, 1);
                return;
            }

            // Mapeo previo de asignados
            data.forEach(p => {
                if (p.paqueteria_asignada && !ordenesAsignadas[p.orden_surtido]) {
                    let iconoGuardar = 'bi-send-check-fill';
                    let textoBotonGuardar = 'Asignado';
                    if (p.paqueteria_asignada === 'local') { iconoGuardar = 'bi-truck'; textoBotonGuardar = 'Ruta Local'; } 
                    else if (p.paqueteria_asignada.toLowerCase() === 'almex') { iconoGuardar = 'bi-box-seam-fill'; textoBotonGuardar = 'ALMEX'; } 
                    else if (p.paqueteria_asignada.toLowerCase() === 'estafeta') { iconoGuardar = 'bi-send-check-fill'; textoBotonGuardar = 'Estafeta'; } 
                    else { iconoGuardar = 'bi-box-fill'; textoBotonGuardar = p.paqueteria_asignada.toUpperCase(); }

                    ordenesAsignadas[p.orden_surtido] = { paqueteria: p.paqueteria_asignada, icono: iconoGuardar, textoBoton: textoBotonGuardar };
                }
            });

            // Filtros
            let pedidosPendientes = data.filter(p => !p.paqueteria_asignada && p.status !== 'Enviado');
            
            let datosFiltrados = pedidosPendientes.filter(p => {
                if (!terminoBusqueda) return true;
                
                // Busca coincidencia en ABSOLUTAMENTE TODOS los valores del pedido
                return Object.values(p).some(valor => {
                    if (valor !== null && valor !== undefined) {
                        return valor.toString().toLowerCase().includes(terminoBusqueda);
                    }
                    return false;
                });
            });

            // Validar si la búsqueda no arrojó ningún resultado
            if (datosFiltrados.length === 0 && terminoBusqueda !== '') {
                tbody.innerHTML = `
                    <tr>
                        <td colspan="8" class="text-center" style="padding-top: 5vh; padding-bottom: 5vh;">
                            <div class="d-flex flex-column align-items-center justify-content-center">
                                <i class="bi bi-search text-muted opacity-50 mb-3" style="font-size: 2.5rem;"></i>
                                <h5 class="fw-bold text-dark">No se encontraron resultados</h5>
                                <p class="text-muted small">No hay pedidos que coincidan con "<b>${terminoBusqueda}</b>"</p>
                            </div>
                        </td>
                    </tr>`;
                renderizarPaginacion(0, 1);
                return; 
            }

            // Paginación Math
            const totalPedidos = datosFiltrados.length;
            const totalPaginas = Math.max(1, Math.ceil(totalPedidos / PEDIDOS_POR_PAGINA));
            if (paginaActual > totalPaginas) paginaActual = totalPaginas;
            if (paginaActual < 1) paginaActual = 1;

            const inicio = (paginaActual - 1) * PEDIDOS_POR_PAGINA;
            const fin = inicio + PEDIDOS_POR_PAGINA;
            const datosPagina = datosFiltrados.slice(inicio, fin);

            renderizarPaginacion(totalPedidos, totalPaginas);

            // Renderizar Filas con Animación (Staggered fade in)
            datosPagina.forEach((p, index) => {
                const yaAsignada = ordenesAsignadas[p.orden_surtido];
                
                const estatusCrudo = p.status ? p.status.toLowerCase() : '';
                const estaEnProceso = ['pendiente', 'en curso', 'surtido parcial', 'empaque', 'empacando', 'surtiendo'].includes(estatusCrudo);

                // Usamos clases personalizadas para forzar el color de fondo en toda la fila
                const claseFilaBg = yaAsignada ? 'fila-asignada' : (estaEnProceso ? 'fila-empaque' : '');
                const estaEnMemoria = ordenesSeleccionadas.has(p.orden_surtido.toString()) ? 'checked' : '';
                
                let checkboxHtml = ''; let htmlBoton = '';

                if (estaEnProceso) {
                    checkboxHtml = `<input class="form-check-input check-scale shadow-sm" type="checkbox" disabled title="Aún en empaque">`;
                    htmlBoton = `<div class="badge bg-warning text-dark px-3 py-2 shadow-sm rounded-pill"><i class="bi bi-box-seam me-1"></i> En Empaque</div>`;
                } else if (yaAsignada) {
                    checkboxHtml = `<input class="form-check-input check-scale shadow-sm" type="checkbox" disabled>`;
                    htmlBoton = `
                        <button type="button" class="btn btn-success btn-sm rounded-pill fw-bold btn-hover-scale shadow-sm" 
                            data-bs-toggle="modal" data-bs-target="#modalAccion"
                            data-orden="${p.orden_surtido}" data-factura="${p.factura}"
                            data-ciudad="${p.ciudad}" data-estado="${p.estado}"
                            data-volumen="15" data-embalaje="cajas" title="Modificar asignación">
                            <i class="${yaAsignada.icono} me-1"></i> ${yaAsignada.textoBoton}
                        </button>`;
                } else {
                    checkboxHtml = `<input class="form-check-input check-scale shadow-sm check-orden border-primary border-opacity-50" type="checkbox" value="${p.orden_surtido}" data-ciudad="${p.ciudad}" ${estaEnMemoria}>`;
                    htmlBoton = `
                        <button type="button" class="btn btn-outline-primary btn-sm rounded-circle fw-bold btn-hover-scale btn-opciones d-flex align-items-center justify-content-center mx-auto" 
                            style="width: 32px; height: 32px;"
                            data-bs-toggle="modal" data-bs-target="#modalAccion"
                            data-orden="${p.orden_surtido}" data-factura="${p.factura}"
                            data-ciudad="${p.ciudad}" data-estado="${p.estado}"
                            data-volumen="15" data-embalaje="cajas" title="Asignar envío">
                            <i class="bi bi-three-dots"></i>
                        </button>`;
                }

                const formato = (p.volumen || 'Sin empaque').toLowerCase();
                let iconBgClass = 'bg-secondary bg-opacity-10 text-secondary'; 
                let iconClass = 'bi-box'; 

                if (formato.includes('pallet') && formato.includes('caja')) {
                    iconBgClass = 'bg-danger bg-opacity-10 text-danger'; iconClass = 'bi-boxes';
                } else if (formato.includes('pallet')) {
                    iconBgClass = 'bg-warning bg-opacity-10 text-warning'; iconClass = 'bi-layers';
                } else if (formato.includes('caja')) {
                    iconBgClass = 'bg-info bg-opacity-10 text-info'; iconClass = 'bi-box-seam';
                }
                
                const tr = document.createElement('tr');

                // Condición: Si es silencioso, inyectamos la fila sin la clase de animación
                if (silencioso) {
                    tr.className = claseFilaBg; 
                } else {
                    tr.className = `row-animate ${claseFilaBg}`;
                    tr.style.animationDelay = `${index * 0.04}s`; // Efecto cascada
                }
                
                tr.innerHTML = `
                    <td class="text-center align-middle">${checkboxHtml}</td>
                    <td>
                        <div class="fw-bold text-dark mb-1 text-tv-city lh-sm d-flex flex-column">
                            <span>${p.ciudad}</span>
                            <span class="text-muted small fw-medium">${p.estado}</span>
                        </div>
                    </td>
                    <td><span class="font-monospace fw-bold text-tv-order bg-primary bg-opacity-10 px-2 py-1 rounded text-primary border border-primary border-opacity-25 shadow-sm">#${p.orden_surtido}</span></td>
                    <td><span class="font-monospace fw-bold text-dark bg-light px-2 py-1 rounded border border-secondary border-opacity-25 shadow-sm text-tv-invoice">#${p.factura}</span></td>
                    <td>
                        <div class="d-flex align-items-center btn-ver-empaque rounded-3 p-1 transition-all hover-lift" 
                            style="cursor: pointer;" data-orden="${p.orden_surtido}" data-en-proceso="${estaEnProceso}">
                            <div class="bulto-icon ${iconBgClass} me-3 shadow-sm"><i class="bi ${iconClass} fs-5"></i></div>
                            <div class="lh-sm text-start">
                                <strong class="d-block m-0 text-dark" style="font-size: 0.95rem;">${p.volumen || 'N/A'}</strong>
                                <small class="text-primary fw-semibold" style="font-size: 0.75rem;"><i class="bi bi-search me-1"></i>Contenido</small>
                            </div>
                        </div>
                    </td>
                    <td><div class="fw-semibold text-dark text-tv-client text-truncate-client" title="${p.cliente}">${p.cliente}</div></td>
                    <td><div class="text-secondary fw-medium text-tv-time d-flex align-items-center"><i class="bi bi-clock-history me-2 text-primary opacity-75"></i>${p.finished_at}</div></td>
                    <td class="text-center">${htmlBoton}</td>
                `;
                tbody.appendChild(tr);
            });
        })
        .catch(error => {
            console.error("Error conectando con el servidor:", error);
            const tbody = document.querySelector('#tablaPedidos tbody');
            tbody.innerHTML = `<tr><td colspan="8" class="text-center text-danger py-5 fw-bold"><i class="bi bi-exclamation-triangle fs-3 d-block mb-2"></i>Error al cargar los datos. Revisa tu conexión.</td></tr>`;
        });
}

// Paginación visual
function renderizarPaginacion(totalPedidos, totalPaginas) {
    const infoEl = document.getElementById('paginacionInfo');
    const controlesEl = document.getElementById('paginacionControles');
    if (!infoEl || !controlesEl) return;

    if (totalPedidos === 0) {
        infoEl.innerHTML = '<i class="bi bi-bar-chart-fill text-muted opacity-50"></i> Mostrando 0 de 0 pedidos';
    } else {
        const inicio = (paginaActual - 1) * PEDIDOS_POR_PAGINA + 1;
        const fin = Math.min(paginaActual * PEDIDOS_POR_PAGINA, totalPedidos);
        infoEl.innerHTML = `<i class="bi bi-bar-chart-fill text-primary"></i> Mostrando <strong class="text-dark">${inicio}-${fin}</strong> de <strong class="text-dark">${totalPedidos}</strong> pedidos`;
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
                ordenesSeleccionadas.clear();
                evaluarSeleccion();
                actualizarPedidos(true); // Pasar true para mostrar skeleton al cambiar pag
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

// INICIALIZACIÓN Y EVENTOS
document.addEventListener("DOMContentLoaded", () => {
    
    // Búsqueda fluida (Debounce)
    const buscadorPedidos = document.getElementById('buscadorPedidos');
    let timeoutBuscador = null;

    if (buscadorPedidos) {
        buscadorPedidos.addEventListener('input', () => {
            clearTimeout(timeoutBuscador);
            timeoutBuscador = setTimeout(() => {
                paginaActual = 1; 
                ordenesSeleccionadas.clear();
                evaluarSeleccion();
                actualizarPedidos(true); // true = force skeleton loader
            }, 400); 
        });
    }

    // Modal Action
    const selectPaqueteria = document.getElementById('selectPaqueteria');
    const divOpcionesLocales = document.getElementById('divOpcionesLocales'); 
    const btnConfirmarEnvio = document.getElementById('btnConfirmarEnvio');
    const modalAccionElement = document.getElementById('modalAccion');

    let botonFilaActiva = null; 
    let ordenActual = null; 
    let htmlOpcionesChofer = '<option value="" selected disabled>Seleccione al chofer en turno...</option>';
    let htmlOpcionesAuxiliar = '<option value="" selected>Ninguno</option>';
    let contadorUnidades = 1;

    function cargarOperadores() {
        fetch('/admin/api/obtener_operadores')
            .then(response => response.json())
            .then(data => {
                data.forEach(op => {
                    const option = `<option value="${op.id}">${op.nombre} ${op.apellido}</option>`;
                    htmlOpcionesChofer += option;
                    htmlOpcionesAuxiliar += option;
                });
                const selectChofer = document.querySelector('.select-chofer');
                const selectAux1 = document.querySelector('.select-aux1');
                const selectAux2 = document.querySelector('.select-aux2');
                const selectAux3 = document.querySelector('.select-aux3');
                
                if(selectChofer) selectChofer.innerHTML = htmlOpcionesChofer;
                if(selectAux1) selectAux1.innerHTML = htmlOpcionesAuxiliar;
                if(selectAux2) selectAux2.innerHTML = htmlOpcionesAuxiliar;
                if(selectAux3) selectAux3.innerHTML = htmlOpcionesAuxiliar;
            })
            .catch(error => console.error("Error al cargar operadores:", error));
    }
    cargarOperadores(); 

    // Añadir camiones visualmente agradables
    const btnAgregarUnidad = document.getElementById('btnAgregarUnidad');
    if (btnAgregarUnidad) {
        btnAgregarUnidad.addEventListener('click', () => {
            contadorUnidades++;
            const container = document.getElementById('contenedorUnidadesLocales');
            const nuevoBloque = document.createElement('div');
            
            nuevoBloque.className = "unidad-local-block bg-white p-4 rounded-3 border border-primary border-opacity-25 mb-3 position-relative shadow-sm hover-lift form-slide-down";
            nuevoBloque.innerHTML = `
                <button type="button" class="btn-close position-absolute top-0 end-0 m-3 btn-eliminar-unidad bg-danger bg-opacity-25 shadow-sm rounded-circle p-2" aria-label="Cerrar"></button>
                <h6 class="fw-bold text-primary mb-3 unidad-title border-bottom pb-2"><i class="bi bi-truck me-2"></i>Unidad ${contadorUnidades}</h6>
                <div class="row g-3 mb-3">
                    <div class="col-md-6">
                        <label class="form-label fw-bold text-secondary small text-uppercase">Chofer Titular *</label>
                        <select class="form-select shadow-sm border-primary border-opacity-25 select-chofer">${htmlOpcionesChofer}</select>
                    </div>
                    <div class="col-md-6">
                        <label class="form-label fw-bold text-secondary small text-uppercase">Unidad *</label>
                        <select class="form-select shadow-sm border-primary border-opacity-25 select-unidad">
                            <option value="" selected disabled>Seleccione la unidad...</option>
                            <option value="super_duty">Super Duty</option>
                            <option value="nissan_np300">Nissan NP300</option>
                            <option value="march_operaciones">March Operaciones</option>
                            <option value="march_administracion">March Administración</option>
                            <option value="camion_internacional">Camión Internacional</option>
                        </select>
                    </div>
                </div>
                <div class="row g-2">
                    <div class="col-12"><span class="small fw-bold text-muted bg-light px-2 rounded">Personal de Apoyo (Opcional)</span></div>
                    <div class="col-md-4"><select class="form-select form-select-sm shadow-sm border-0 bg-light select-aux1">${htmlOpcionesAuxiliar}</select></div>
                    <div class="col-md-4"><select class="form-select form-select-sm shadow-sm border-0 bg-light select-aux2">${htmlOpcionesAuxiliar}</select></div>
                    <div class="col-md-4"><select class="form-select form-select-sm shadow-sm border-0 bg-light select-aux3">${htmlOpcionesAuxiliar}</select></div>
                </div>
            `;
            container.appendChild(nuevoBloque);

            nuevoBloque.querySelector('.btn-eliminar-unidad').addEventListener('click', function() {
                nuevoBloque.remove();
                let cuenta = 1;
                document.querySelectorAll('.unidad-local-block').forEach(bloque => {
                    bloque.querySelector('.unidad-title').innerHTML = `<i class="bi bi-truck me-2"></i>Unidad ${cuenta}`;
                    cuenta++;
                });
                contadorUnidades = cuenta - 1;
            });
        });
    }

    let ordenesParaAsignar = [];

    if (modalAccionElement) {
        modalAccionElement.addEventListener('show.bs.modal', function (event) {
            botonFilaActiva = event.relatedTarget; 
            ordenesParaAsignar = []; 
            let ciudadFiltro = "";
            let volumen = 0;
            let embalaje = "cajas";

            if (botonFilaActiva.id === 'btnAsignarMasivo') {
                ordenesParaAsignar = Array.from(ordenesSeleccionadas.keys());
                ciudadFiltro = Array.from(ordenesSeleccionadas.values())[0] || "";
                volumen = 1; 
                embalaje = "cajas";
            } else {
                const ordenSurtido = botonFilaActiva.getAttribute('data-orden');
                ordenesParaAsignar.push(ordenSurtido);
                ciudadFiltro = botonFilaActiva.getAttribute('data-ciudad') || "";
                volumen = parseInt(botonFilaActiva.getAttribute('data-volumen') || 0);
                embalaje = botonFilaActiva.getAttribute('data-embalaje') || "cajas";
                ordenActual = ordenSurtido; 
            }

            // Etiquetas bonitas para las ordenes
            document.getElementById('lblOrdenesAsignar').innerHTML = ordenesParaAsignar.map(o => `<span class="badge bg-primary bg-gradient text-white fs-6 shadow-sm border border-primary px-3 py-2 rounded-pill"><i class="bi bi-tag-fill me-1 opacity-75"></i>#${o}</span>`).join('');
            
            let paqueteriaSugerida = "";
            let justificacion = "";
            const textoRecomendacion = document.getElementById('textoRecomendacion');

            const normalizarTexto = (texto) => texto.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").trim();
            const ciudadNormalizada = normalizarTexto(ciudadFiltro);

            const catalogoPaqueterias = {
                "hermosillo": "almex", "cd. obregon": "estafeta", "los mochis": "almex",
                "culiacan": "almex", "durango": "estafeta", "torreon": "almex",
                "chihuahua": "almex", "aguascalientes": "almex", "queretaro": "almex",
                "san luis potosi": "almex", "leon": "estafeta", "guadalajara": "estafeta",
                "morelia": "almex", "saltillo": "almex", "xalapa": "estafeta",
                "veracruz": "almex", "colima": "estafeta", "coatzacoalcos": "almex",
                "tampico": "almex", "puebla": "estafeta", "villahermosa": "almex",
                "tuxtla gutierrez": "almex", "monterrey": "almex", "tepic": "estafeta",
                "merida": "almex", "oaxaca": "estafeta", "mazatlan": "almex",
                "cuernavaca": "almex", "toluca": "almex", "pachuca": "almex",
                "cancun": "almex", "delegacion iztacalco": "almex", "delegacion azcapotzalco": "almex",
                "zacatecas": "almex", "tlalnepantla": "almex", "acapulco": "estafeta",
                "irapuato": "almex", "coacalco": "almex", "tlaxcala": "estafeta",
                "campeche": "estafeta", "delegacion tlalpan": "almex", "uruapan": "estafeta",
                "ciudad victoria": "almex", "celaya": "almex", "santa catarina": "almex",
                "ciudad juarez": "estafeta", "tijuana": "almex", "ensenada": "estafeta",
                "la paz": "almex", "tapachula": "almex", "chetumal": "estafeta", "reynosa": "almex"
            };

            if (ciudadNormalizada === 'zapopan') {
                paqueteriaSugerida = "local"; justificacion = `Destino en <strong>Zapopan</strong>. Ruta local recomendada.`;
            } else if(embalaje === 'cajas' ){
                paqueteriaSugerida = "estafeta"; justificacion = `Carga en cajas. Se sugiere <strong>Estafeta</strong>.`;
            } else if (catalogoPaqueterias[ciudadNormalizada]) {
                paqueteriaSugerida = catalogoPaqueterias[ciudadNormalizada]; justificacion = `El catálogo indica <strong>${paqueteriaSugerida.toUpperCase()}</strong> para ${ciudadFiltro}.`;
            } else {
                if (embalaje === 'pallets' || volumen >= 15) { paqueteriaSugerida = "almex"; justificacion = `Alto volumen de carga. Se recomienda <strong>ALMEX</strong>.`; }
                else { paqueteriaSugerida = "estafeta"; justificacion = `Volumen estándar. Se recomienda <strong>Estafeta</strong>.`; }
            }

            if (botonFilaActiva.id !== 'btnAsignarMasivo' && ordenesAsignadas[ordenActual]) {
                if (textoRecomendacion) textoRecomendacion.innerHTML = `<span class="badge bg-warning text-dark mb-2 shadow-sm"><i class="bi bi-pencil-square me-1"></i>Modificando Asignación Existente</span><br>` + justificacion;
                selectPaqueteria.value = ordenesAsignadas[ordenActual].paqueteria;
            } else {
                if (textoRecomendacion) textoRecomendacion.innerHTML = justificacion;
                selectPaqueteria.value = paqueteriaSugerida;
            }
            selectPaqueteria.dispatchEvent(new Event('change'));
        });
        
        modalAccionElement.addEventListener('hidden.bs.modal', function () {
            const extraBlocks = document.querySelectorAll('.unidad-local-block');
            for(let i = 1; i < extraBlocks.length; i++) extraBlocks[i].remove();
            contadorUnidades = 1;
            const blockBase = extraBlocks[0];
            if(blockBase) {
                blockBase.querySelectorAll('select').forEach(s => s.value = "");
            }
        });
    }

    const divOpcionesOtro = document.getElementById('divOpcionesOtro');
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
            const otroNombre = document.getElementById('inputOtroNombre')?.value.trim();
            const otroGuia = document.getElementById('inputOtroGuia')?.value.trim();
            
            if (!opcion) { showToast("Por favor, seleccione una opción de envío.", "warning"); return; }
            if (opcion === 'local') {
                let todasLlenas = true;
                document.querySelectorAll('.unidad-local-block').forEach(bloque => {
                    const chofer = bloque.querySelector('.select-chofer').value;
                    const unidad = bloque.querySelector('.select-unidad').value;
                    if (!chofer || !unidad) todasLlenas = false;
                    unidadesLocalesData.push({ chofer, unidad, auxiliar1: bloque.querySelector('.select-aux1').value || null, auxiliar2: bloque.querySelector('.select-aux2').value || null, auxiliar3: bloque.querySelector('.select-aux3').value || null });
                });
                if (!todasLlenas) { showToast("Seleccione chofer y unidad para TODOS los camiones.", "warning"); return; }
            } else if (opcion === 'otro') {
                if (!otroNombre || !otroGuia) { showToast("Ingrese el nombre de la paquetería y número de guía.", "warning"); return; }
            }

            if (ordenesParaAsignar.length === 0) { showToast("Seleccione al menos una orden.", "error"); return; }

            const btnTextoOriginal = btnConfirmarEnvio.innerHTML;
            btnConfirmarEnvio.innerHTML = '<span class="spinner-border spinner-border-sm me-2" role="status" aria-hidden="true"></span> Procesando...';
            btnConfirmarEnvio.disabled = true;

            const payload = { ordenes: ordenesParaAsignar, paqueteria: opcion, paqueteria_nombre: opcion === 'otro' ? otroNombre : null, guia_rastreo: opcion === 'otro' ? otroGuia : null, unidades_locales: unidadesLocalesData };

            fetch('/admin/api/asignar_envio', {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify(payload)
            })
            .then(response => response.json())
            .then(data => {
                if (data.status === 'success') {
                    showToast("Envíos asignados correctamente.", "success");
                    let iconoGuardar = 'bi-send-check-fill'; let textoBotonGuardar = 'Asignado';
                    if (opcion === 'local') { iconoGuardar = 'bi-truck'; textoBotonGuardar = 'Ruta Local'; } 
                    else if (opcion === 'almex') { iconoGuardar = 'bi-box-seam-fill'; textoBotonGuardar = 'ALMEX'; } 
                    else if (opcion === 'estafeta') { iconoGuardar = 'bi-send-check-fill'; textoBotonGuardar = 'Estafeta'; } 
                    else if (opcion === 'otro') { iconoGuardar = 'bi-box-fill'; textoBotonGuardar = otroNombre.toUpperCase(); }

                    ordenesParaAsignar.forEach(ord => {
                        ordenesAsignadas[ord] = { paqueteria: opcion, icono: iconoGuardar, textoBoton: textoBotonGuardar };
                    });

                    ordenesSeleccionadas.clear(); evaluarSeleccion();
                    bootstrap.Modal.getInstance(modalAccionElement).hide();
                    actualizarPedidos();
                } else {
                    showToast("Hubo un error al guardar: " + data.message, "error");
                }
            })
            .catch(error => { console.error('Error:', error); showToast("Error de conexión al intentar guardar.", "error"); })
            .finally(() => { btnConfirmarEnvio.innerHTML = btnTextoOriginal; btnConfirmarEnvio.disabled = false; });
        });
    }

    actualizarPedidos();
    setInterval(() => actualizarPedidos(false, true), 15000); // 15 segs, no muestra skeleton
});

function evaluarSeleccion() {
    const controlesMasivos = document.getElementById('controlesMasivos');
    const cuentaSeleccionados = document.getElementById('cuentaSeleccionados');
    if (ordenesSeleccionadas.size > 0) {
        controlesMasivos.classList.remove('d-none');
        cuentaSeleccionados.innerText = ordenesSeleccionadas.size;
    } else {
        controlesMasivos.classList.add('d-none');
        const checkAll = document.getElementById('checkAll');
        if (checkAll) checkAll.checked = false;
    }
}

document.getElementById('tablaPedidos').addEventListener('change', function(e) {
    if (e.target.classList.contains('check-orden')) {
        const ordenVal = e.target.value; const ciudadVal = e.target.getAttribute('data-ciudad');
        if (e.target.checked) ordenesSeleccionadas.set(ordenVal, ciudadVal); 
        else ordenesSeleccionadas.delete(ordenVal);
        evaluarSeleccion();
    } else if (e.target.id === 'checkAll') {
        const isChecked = e.target.checked;
        document.querySelectorAll('.check-orden').forEach(chk => {
            if (!chk.disabled) {
                chk.checked = isChecked;
                if (isChecked) ordenesSeleccionadas.set(chk.value, chk.getAttribute('data-ciudad'));
                else ordenesSeleccionadas.delete(chk.value);
            }
        });
        evaluarSeleccion();
    }
});

// Lógica para abrir el modal de contenido de cajas
document.getElementById('tablaPedidos').addEventListener('click', function(e) {
    const btnEmpaque = e.target.closest('.btn-ver-empaque');
    if (!btnEmpaque) return;

    const ordenSurtido = btnEmpaque.getAttribute('data-orden');
    const enProceso = btnEmpaque.getAttribute('data-en-proceso') === 'true'; // Leemos si está en amarillo
    
    // Mostramos u ocultamos la leyenda dependiendo del estado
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
    
    document.getElementById('empaqueOrdenTitulo').textContent = `#${ordenSurtido}`;
    const contenedor = document.getElementById('contenedorCajasModal');
    
    // Estado de carga original
    contenedor.innerHTML = `
        <div class="text-center py-4 text-muted">
            <div class="spinner-border text-primary mb-2" role="status"></div>
            <p class="mb-0 fw-semibold">Consultando contenido...</p>
        </div>
    `;
    
    modal.show();

    // Consultar a la API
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

            // 1. SEPARAR PADRES E HIJOS
            const padres = data.cajas.filter(c => c.parent_bulto_id === null);
            const hijos = data.cajas.filter(c => c.parent_bulto_id !== null);

            // Función auxiliar para dibujar los productos (SKUs)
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

            // Función auxiliar para dibujar un contenedor "Hijo" (Cajas anidadas)
            const renderizarHijo = (caja) => {
                const colorTheme = caja.tipo.toLowerCase() === 'pallet' ? 'warning' : 'info';
                const iconTheme = caja.tipo.toLowerCase() === 'pallet' ? 'bi-layers' : 'bi-box-seam';
    
                // Mostramos la guía asignada si existe
                const guiaBadge = caja.guia_asignada 
                    ? `<span class="badge bg-secondary ms-3"><i class="bi bi-upc-scan me-1"></i>${caja.guia_asignada}</span>` 
                    : '';
    
                return `
                    <div class="card border-${colorTheme} border-opacity-50 shadow-sm mb-3">
                        <!-- Convertimos el header en un botón colapsable -->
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
            
                        <!-- Contenedor colapsable (oculto por defecto) -->
                        <div class="collapse" id="collapseCaja${caja.id_caja}">
                            <ul class="list-group list-group-flush bg-white">
                                ${renderizarItems(caja.items)}
                            </ul>
                        </div>
                    </div>
                `;
            };

            // 2. DIBUJAR LOS CONTENEDORES PADRE
            padres.forEach((padre) => {
                const isPallet = padre.tipo.toLowerCase() === 'pallet';
                const colorTheme = isPallet ? 'warning' : 'info';
                const iconTheme = isPallet ? 'bi-layers' : 'bi-box-seam';
    
                // Etiqueta de guía para el padre
                const guiaBadge = padre.guia_asignada 
                    ? `<span class="badge bg-secondary mt-1"><i class="bi bi-upc-scan me-1"></i>${padre.guia_asignada}</span>` 
                    : '';

                // Buscar si este padre tiene hijos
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
                        </div>
                    `;
                }

                // Armar la tarjeta completa del Padre
                contenedor.innerHTML += `
                    <div class="card border-${colorTheme} border-opacity-50 shadow mb-4">
                        <!-- Header Clickable del Padre -->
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
            
                        <!-- Cuerpo colapsable (oculto por defecto) que engloba SKUs sueltos y cajas internas -->
                        <div class="collapse" id="collapsePadre${padre.id_caja}">
                            <ul class="list-group list-group-flush bg-white">
                                ${renderizarItems(padre.items)}
                            </ul>
                            ${contenedorHijosHtml}
                        </div>
                    </div>
                `;
            });

            // Cajas "huérfanas"
            const hijosHuerfanos = hijos.filter(h => !padres.some(p => p.id_caja === h.parent_bulto_id));
            hijosHuerfanos.forEach(huerfano => {
                contenedor.innerHTML += renderizarHijo(huerfano);
            });
        })
        .catch(error => {
            console.error("Error cargando empaque:", error);
            contenedor.innerHTML = `
                <div class="alert alert-danger shadow-sm mb-0">
                    <i class="bi bi-x-circle me-2"></i> Error al conectar con el servidor.
                </div>`;
        });
});