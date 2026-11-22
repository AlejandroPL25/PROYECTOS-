document.addEventListener("DOMContentLoaded", function() {
    const inputBusqueda = document.getElementById('buscarSerie');
    if (inputBusqueda) {
        inputBusqueda.addEventListener('keyup', function() {
            const term = this.value.toLowerCase();
            const filas = document.querySelectorAll('.fila-serie');
            
            filas.forEach(function(fila) {
                const serie = fila.querySelector('.celda-codigo').textContent.toLowerCase();
                const sku = fila.querySelector('.celda-sku').textContent.toLowerCase();
                
                // Ahora busca coincidencias tanto en serie como en SKU
                if(serie.includes(term) || sku.includes(term)) {
                    fila.style.display = '';
                } else {
                    fila.style.display = 'none';
                }
            });
        });
    }

    // Delegación de eventos para optimizar el rendimiento de la tabla masiva
    document.body.addEventListener('submit', function(e) {
        if (e.target.classList.contains('form-eliminar')) {
            e.preventDefault(); 
            
            const form = e.target;
            const msg = form.getAttribute('data-msg');
            const btn = form.querySelector('.btn-eliminar-rapido');
            
            if (confirm(msg)) {
                // Indicador visual inmediato, anula el congelamiento
                btn.innerHTML = '<span class="spinner-border spinner-border-sm"></span>';
                btn.disabled = true;
                
                form.submit();
            }
        }
    });
});

// --- INICIO DE NUEVA LÓGICA DRAG AND DROP ---
let inventarioGlobal = [];
let orderId = "";

document.addEventListener("DOMContentLoaded", function() {
    // 1. Cargamos la configuración enviada desde el HTML
    if (window.PedidoConfig) {
        orderId = window.PedidoConfig.orderId;
        
        // Mapeamos los nombres de las cajas a sus IDs reales para la BD
        inventarioGlobal = window.PedidoConfig.inventarioInicial.map(item => {
            const idReal = window.PedidoConfig.cajas[item.caja_inicial_id] || "";
            return {
                ...item,
                caja_inicial_id: idReal,
                caja_actual_id: idReal
            };
        });
    }

    // 2. Eventos para quitar los bordes de la zona cuando el ratón sale
    document.querySelectorAll('.drop-zone').forEach(zone => {
        zone.addEventListener('dragleave', function(e) {
            this.classList.remove('dragover');
        });
    });
});

function renderZonas() {
    // Aplicamos la restricción antes de dibujar
    bloquearOpcionesDuplicadas();

    const idOrigen = document.getElementById('select-origen').value;
    const idDestino = document.getElementById('select-destino').value;
    
    dibujarCaja(idOrigen, 'zona-origen', 'count-origen');
    dibujarCaja(idDestino, 'zona-destino', 'count-destino');
    evaluarCambios();
}

function bloquearOpcionesDuplicadas() {
    const selectOrigen = document.getElementById('select-origen');
    const selectDestino = document.getElementById('select-destino');

    const valOrigen = selectOrigen.value;
    const valDestino = selectDestino.value;

    // Bloquear en el select Destino la opción elegida en Origen
    Array.from(selectDestino.options).forEach(opt => {
        if (opt.value !== "") {
            opt.disabled = (opt.value === valOrigen);
        }
    });

    // Bloquear en el select Origen la opción elegida en Destino
    Array.from(selectOrigen.options).forEach(opt => {
        if (opt.value !== "") {
            opt.disabled = (opt.value === valDestino);
        }
    });
}

function dibujarCaja(cajaId, zonaId, countId) {
    const zona = document.getElementById(zonaId);
    const countEl = document.getElementById(countId);
    const countAnterior = countEl ? countEl.innerText : null;

    if (!cajaId) {
        zona.innerHTML = '<div class="text-center text-muted mt-5 empty-msg"><i class="bi bi-inbox fs-1"></i><br>Selecciona una caja arriba</div>';
        if (countEl) countEl.innerText = "0";
        return;
    }

    const items = inventarioGlobal.filter(i => i.caja_actual_id === cajaId);

    if (countEl) {
        countEl.innerText = items.length;
        // Pequeño "rebote" en el contador cuando cambia la cantidad
        if (countAnterior !== null && countAnterior !== String(items.length)) {
            countEl.classList.remove('count-badge-bump');
            void countEl.offsetWidth; // fuerza reflow para poder relanzar la animación
            countEl.classList.add('count-badge-bump');
        }
    }

    if (items.length === 0) {
        zona.innerHTML = '<div class="text-center text-muted mt-5"><i class="bi bi-wind fs-1"></i><br>Contenedor Vacío</div>';
        return;
    }

    zona.innerHTML = items.map((item, idx) => `
        <div class="serie-drag-item" style="--i:${idx}" draggable="true" data-serie="${item.serie}" 
            onclick="toggleSelection(this)" ondragstart="dragStart(event)" ondragend="dragEnd(event)">
            <div class="d-flex justify-content-between align-items-center mb-1">
                <strong class="font-monospace text-dark fs-6">${item.serie}</strong>
                <span class="badge bg-secondary">${item.sku}</span>
            </div>
            <div class="small text-muted text-truncate" title="${item.nombre}">${item.nombre}</div>
        </div>
    `).join('');
}

function toggleSelection(el) {
    el.classList.toggle('selected');
}

function dragStart(e) {
    let target = e.currentTarget;
    
    if(!target.classList.contains('selected')) {
        document.querySelectorAll('.serie-drag-item.selected').forEach(el => el.classList.remove('selected'));
        target.classList.add('selected');
    }
    
    let selectedItems = document.querySelectorAll('.serie-drag-item.selected');
    let selectedSeries = Array.from(selectedItems).map(el => el.getAttribute('data-serie'));
    
    e.dataTransfer.setData('text/plain', JSON.stringify(selectedSeries));
    e.dataTransfer.effectAllowed = 'move';

    // Resaltar ambas zonas como "destinos posibles"
    document.querySelectorAll('.drop-zone').forEach(z => z.classList.add('drag-active'));

    // 1. MAGIA VISUAL: CLON FANTASMA APILADO (TIPO BARAJA)
    const oldGhost = document.getElementById('dnd-ghost');
    if (oldGhost) oldGhost.remove();

    const ghostContainer = document.createElement('div');
    ghostContainer.id = 'dnd-ghost';
    ghostContainer.style.position = 'absolute';
    ghostContainer.style.top = '-10000px';
    ghostContainer.style.left = '-10000px'; 
    
    // Le damos medidas explícitas para que la foto no salga de 0x0 pixeles
    ghostContainer.style.width = target.offsetWidth + 'px';
    ghostContainer.style.height = (target.offsetHeight + 20) + 'px'; 
    ghostContainer.style.pointerEvents = 'none';
    
    // Creamos hasta 3 tarjetas para simular el "Stack" sin saturar la memoria
    let maxCards = Math.min(selectedItems.length, 3);
    for(let i = 0; i < maxCards; i++) {
        let card = target.cloneNode(true);
        card.classList.remove('selected');
        
        // ¡EL SECRETO! Matamos la animación para que no salga transparente en la foto
        card.style.animation = 'none';
        card.style.transition = 'none';
        card.style.opacity = '1';
        
        card.style.position = 'absolute';
        card.style.top = (i * 6) + 'px';  // Desfase hacia abajo
        card.style.left = (i * 6) + 'px'; // Desfase hacia la derecha
        card.style.width = '100%';
        // Le damos un contraste exagerado para pelear contra la transparencia del navegador
        card.style.backgroundColor = '#f8f9fa'; // Fondo ligeramente gris
        card.style.border = '3px solid #0a58ca'; // Borde azul aún más grueso y oscuro
        card.style.boxShadow = '0 10px 20px rgba(0,0,0,0.8)'; // Sombra negra muy fuerte
        card.style.transform = `rotate(${i === 0 ? -1.5 : 2 * i}deg)`;
        card.style.zIndex = 100 - i;
        
        // Al primer elemento le ponemos el globo rojo con el total
        if (i === 0 && selectedItems.length > 1) {
            const badge = document.createElement('div');
            badge.className = 'badge bg-danger rounded-circle position-absolute';
            badge.style.top = '-10px';
            badge.style.right = '-10px';
            badge.style.fontSize = '1.2rem';
            badge.style.padding = '8px 12px';
            badge.style.boxShadow = '0 2px 5px rgba(0,0,0,0.5)';
            badge.style.zIndex = '999';
            badge.innerText = selectedItems.length;
            card.appendChild(badge);
        }
        ghostContainer.appendChild(card);
    }
    
    document.body.appendChild(ghostContainer);
    
    // El navegador ahora sí puede tomar una foto nítida y visible
    e.dataTransfer.setDragImage(ghostContainer, target.offsetWidth / 2, target.offsetHeight / 2);

    // 2. MAGIA DE DESAPARICIÓN SEGURA PARA HTML5
    setTimeout(() => {
        selectedItems.forEach(el => {
            el.classList.add('drag-hidden'); 
            el.classList.add('is-dragging'); 
        });
    }, 15);
}

function dragEnd(e) {
    // 1. Borramos el clon fantasma ahora que el arrastre terminó
    const ghost = document.getElementById('dnd-ghost');
    if (ghost) ghost.remove();

    // 2. Quitamos el resaltado de "zonas posibles" al terminar cualquier arrastre
    document.querySelectorAll('.drop-zone').forEach(z => z.classList.remove('drag-active', 'dragover'));

    // 3. Restauramos los artículos ocultos si el arrastre se cancela
    document.querySelectorAll('.serie-drag-item.is-dragging').forEach(el => {
        el.classList.remove('drag-hidden', 'is-dragging');
    });
}

function dragEnd(e) {
    // Quitamos el resaltado de "zonas posibles" al terminar cualquier arrastre
    document.querySelectorAll('.drop-zone').forEach(z => z.classList.remove('drag-active', 'dragover'));

    // Restauramos los artículos ocultos si el arrastre se cancela
    document.querySelectorAll('.serie-drag-item.is-dragging').forEach(el => {
        el.classList.remove('drag-hidden', 'is-dragging');
    });
}

function allowDrop(e) {
    e.preventDefault();
    e.currentTarget.classList.add('dragover');
}

function drop(e, tipoZona) {
    e.preventDefault();
    const zonaEl = e.currentTarget;
    zonaEl.classList.remove('dragover');
    
    // Determinar a qué caja se soltó
    const destSelectId = tipoZona === 'origen' ? 'select-origen' : 'select-destino';
    const destBoxId = document.getElementById(destSelectId).value;
    
    if(!destBoxId) {
        // Sacudida visual + toast en vez de un alert() abrupto
        zonaEl.classList.remove('drop-shake');
        void zonaEl.offsetWidth;
        zonaEl.classList.add('drop-shake');
        mostrarToast('Selecciona primero un contenedor en esta columna.', 'error');
        return;
    }

    try {
        const series = JSON.parse(e.dataTransfer.getData('text/plain'));
        let algoSeMovio = false;
        // Actualizamos la memoria global
        series.forEach(s => {
            let item = inventarioGlobal.find(i => i.serie === s);
            if(item && item.caja_actual_id !== destBoxId) {
                item.caja_actual_id = destBoxId;
                algoSeMovio = true;
            }
        });
        renderZonas();
        if (algoSeMovio) {
            zonaEl.classList.remove('drop-success');
            void zonaEl.offsetWidth;
            zonaEl.classList.add('drop-success');
        }
    } catch(err) {
        console.error("Error al mover", err);
        mostrarToast('No se pudo procesar el movimiento.', 'error');
    }
}

function evaluarCambios() {
    const hayCambios = inventarioGlobal.some(i => i.caja_actual_id !== i.caja_inicial_id);
    const btn = document.getElementById('btn-guardar-movimientos');
    if (btn) btn.disabled = !hayCambios;
}

function guardarMovimientos() {
    const btn = document.getElementById('btn-guardar-movimientos');
    btn.innerHTML = '<span class="spinner-border spinner-border-sm me-2"></span>Guardando...';
    btn.disabled = true;

    // Recolectar solo lo que se movió
    const moves = inventarioGlobal
        .filter(i => i.caja_actual_id !== i.caja_inicial_id)
        .map(i => ({ serie: i.serie, dest_id: i.caja_actual_id }));

    fetch('/admin/api/admin_mover_series_bulk', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ order_id: orderId, moves: moves })
    })
    .then(res => res.json())
    .then(data => {
        if(data.success) {
            location.reload(); // Recarga para ver todo fresco
        } else {
            mostrarToast("Error al guardar: " + data.error, 'error');
            btn.innerHTML = '<i class="bi bi-save2-fill me-2"></i>Guardar Movimientos de Series';
            btn.disabled = false;
        }
    })
    .catch(() => {
        mostrarToast("Error de conexión al guardar los movimientos.", 'error');
        btn.innerHTML = '<i class="bi bi-save2-fill me-2"></i>Guardar Movimientos de Series';
        btn.disabled = false;
    });
}

// --- Pequeño sistema de toasts para feedback no intrusivo ---
function mostrarToast(mensaje, tipo = 'success') {
    let wrap = document.getElementById('dnd-toast-wrap');
    if (!wrap) {
        wrap = document.createElement('div');
        wrap.id = 'dnd-toast-wrap';
        document.body.appendChild(wrap);
    }
    const toast = document.createElement('div');
    toast.className = `dnd-toast toast-${tipo === 'error' ? 'error' : 'success'}`;
    const icono = tipo === 'error' ? 'bi-exclamation-triangle-fill' : 'bi-check-circle-fill';
    toast.innerHTML = `<i class="bi ${icono}"></i><span>${mensaje}</span>`;
    wrap.appendChild(toast);

    setTimeout(() => {
        toast.classList.add('toast-hide');
        setTimeout(() => toast.remove(), 220);
    }, 3200);
}

// MAGIA UI/UX: ANIMACIONES DE ENTRADA Y PESTAÑAS
document.addEventListener("DOMContentLoaded", () => {
    
    // 1. Animación de entrada de la tarjeta principal al cargar la página
    const mainCard = document.querySelector('.card-main');
    if (mainCard) {
        mainCard.style.opacity = '0'; // Ocultar inicialmente
        // Pequeño retraso para que el usuario alcance a ver el efecto
        setTimeout(() => {
            mainCard.classList.add('animate-enter');
        }, 100);
    }

    // 2. Animación en cascada del contenido interior activo por defecto
    animarContenidoTab(document.querySelector('.tab-pane.show.active'));

    // 3. Escuchar el evento de Bootstrap cuando el usuario cambia de pestaña
    const tabElements = document.querySelectorAll('button[data-bs-toggle="pill"]');
    tabElements.forEach(tab => {
        tab.addEventListener('shown.bs.tab', function (event) {
            // event.target es la nueva pestaña activa
            const targetId = event.target.getAttribute('data-bs-target');
            const targetPane = document.querySelector(targetId);
            
            animarContenidoTab(targetPane);
        });
    });

    // Función que toma los elementos dentro de una pestaña y los hace aparecer uno por uno
    function animarContenidoTab(pane) {
        if (!pane) return;
        
        // Seleccionamos los bloques principales dentro de la pestaña para animarlos
        const innerElements = pane.querySelectorAll('form > div, form > button, .alert, .table-responsive, .row > .col-md-6, .d-grid');
        
        innerElements.forEach((el, index) => {
            // Reseteamos la animación
            el.style.animation = 'none';
            el.offsetHeight; // Forzamos reflow (reflujo) del navegador
            
            // Aplicamos la animación con un retraso escalonado (stagger)
            el.style.opacity = '0';
            el.style.animation = `slideUpFade 0.4s cubic-bezier(0.25, 0.8, 0.25, 1) ${index * 0.08}s forwards`;
        });
    }
});