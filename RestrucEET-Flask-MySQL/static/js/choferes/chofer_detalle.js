document.addEventListener('DOMContentLoaded', () => {

    // ==========================================
    // 1. LÓGICA DE LA PIZARRA (FIRMA DIGITAL)
    //    Se mantiene por compatibilidad, pero es
    //    inerte si #pizarra no existe en la vista.
    // ==========================================
    const canvas = document.getElementById('pizarra');

    if (canvas) {
        const ctx = canvas.getContext('2d');
        let dibujando = false;

        function initCanvas() {
            const container = canvas.parentElement;
            canvas.width = container.offsetWidth;
            canvas.height = 250;
            ctx.lineWidth = 3;
            ctx.lineCap = 'round';
            ctx.strokeStyle = '#2c3e50';
        }

        window.addEventListener('load', initCanvas);
        window.addEventListener('resize', initCanvas);

        function getPos(e) {
            const rect = canvas.getBoundingClientRect();
            const clientX = e.touches ? e.touches[0].clientX : e.clientX;
            const clientY = e.touches ? e.touches[0].clientY : e.clientY;
            return { x: clientX - rect.left, y: clientY - rect.top };
        }

        const start = (e) => {
            dibujando = true;
            ctx.beginPath();
            const p = getPos(e);
            ctx.moveTo(p.x, p.y);
        };

        const move = (e) => {
            if (!dibujando) return;
            const p = getPos(e);
            ctx.lineTo(p.x, p.y);
            ctx.stroke();
        };

        const stop = () => { dibujando = false; };

        canvas.addEventListener('mousedown', start);
        canvas.addEventListener('mousemove', move);
        window.addEventListener('mouseup', stop);
        canvas.addEventListener('touchstart', (e) => { e.preventDefault(); start(e); }, { passive: false });
        canvas.addEventListener('touchmove', (e) => { e.preventDefault(); move(e); }, { passive: false });
        canvas.addEventListener('touchend', stop);

        const btnLimpiar = document.getElementById('limpiar');
        if (btnLimpiar) {
            btnLimpiar.onclick = () => ctx.clearRect(0, 0, canvas.width, canvas.height);
        }
    }

    // ==========================================
    // 2. GESTOR GENÉRICO DE FOTOS MÚLTIPLES
    //    Combina fotos tomadas con cámara (una a
    //    la vez) + fotos elegidas de galería
    //    (varias a la vez), con previsualización
    //    y opción de borrar cada una.
    //
    //    NOVEDAD: cada foto se sube de inmediato
    //    por AJAX a /chofer/subir_foto_inmediata
    //    en cuanto se captura/selecciona, en vez
    //    de quedarse solo en memoria del navegador
    //    hasta el clic en "Finalizar Entrega". Así,
    //    si el chofer sale de la página, pierde
    //    señal o se apaga el teléfono antes de
    //    terminar, las fotos que ya alcanzaron a
    //    subirse NO se pierden.
    //
    //    Si una foto no logra subirse (sin señal,
    //    error del servidor, etc.) se queda en el
    //    <input> real como respaldo, para que se
    //    envíe junto con el resto del formulario al
    //    finalizar (el backend ya está preparado
    //    para esto: guardar_lote() se salta los
    //    inputs vacíos, evitando duplicados).
    // ==========================================
    const formEntrega = document.getElementById('form-entrega');
    const orderIdInput = formEntrega ? formEntrega.querySelector('input[name="order_id"]') : null;

    function initMultiPhoto({ captureId, galleryId, previewId, tipoEvidencia, previasKey }) {
        const captureInput = document.getElementById(captureId);
        const galleryInput = document.getElementById(galleryId);
        const previewBox = document.getElementById(previewId);

        // galleryInput es el input real que se envía en el <form>
        if (!galleryInput || !previewBox) {
            return { getCount: () => 0 };
        }

        // Cada elemento: { file, subida, subiendo, fallo }
        //   subida  = true  -> ya está a salvo en el servidor, no se reenvía al final
        //   subiendo = true -> hay una petición en curso ahora mismo
        //   fallo   = true  -> no se pudo subir aún, se enviará como respaldo al finalizar
        let archivos = [];

        // Solo mandamos en el <form> final los archivos que NO se hayan
        // podido subir de inmediato por AJAX (para no duplicarlos).
        function actualizarInputReal() {
            const dt = new DataTransfer();
            archivos.forEach(item => {
                if (!item.subida) dt.items.add(item.file);
            });
            galleryInput.files = dt.files;
        }

        function renderPreviews() {
            previewBox.innerHTML = '';
            archivos.forEach((item, idx) => {
                const url = URL.createObjectURL(item.file);

                const wrapper = document.createElement('div');
                wrapper.className = 'position-relative';
                wrapper.style.width = '80px';
                wrapper.style.height = '80px';

                const img = document.createElement('img');
                img.src = url;
                img.className = 'w-100 h-100 rounded border';
                img.style.objectFit = 'cover';
                img.onload = () => URL.revokeObjectURL(url);

                wrapper.appendChild(img);

                // Indicador visual de estado de guardado
                const estado = document.createElement('span');
                estado.className = 'position-absolute bottom-0 start-0 m-1 badge rounded-pill d-flex align-items-center justify-content-center';
                estado.style.width = '20px';
                estado.style.height = '20px';
                estado.style.padding = '0';

                if (item.subiendo) {
                    estado.classList.add('bg-secondary');
                    estado.title = 'Guardando...';
                    estado.innerHTML = '<span class="spinner-border spinner-border-sm" style="width:10px;height:10px;border-width:2px;"></span>';
                } else if (item.subida) {
                    estado.classList.add('bg-success');
                    estado.title = 'Guardada';
                    estado.innerHTML = '<i class="fas fa-check" style="font-size:10px;"></i>';
                } else if (item.fallo) {
                    estado.classList.add('bg-warning');
                    estado.title = 'Pendiente de guardar, se reintentará al finalizar';
                    estado.innerHTML = '<i class="fas fa-exclamation" style="font-size:10px;"></i>';
                } else {
                    estado.classList.add('bg-secondary');
                    estado.innerHTML = '<span class="spinner-border spinner-border-sm" style="width:10px;height:10px;border-width:2px;"></span>';
                }
                wrapper.appendChild(estado);

                const btnDel = document.createElement('button');
                btnDel.type = 'button';
                btnDel.innerHTML = '<i class="fas fa-times"></i>';
                btnDel.className = 'btn btn-danger btn-sm position-absolute top-0 end-0 p-0';
                btnDel.style.width = '22px';
                btnDel.style.height = '22px';
                btnDel.style.lineHeight = '1';
                btnDel.setAttribute('aria-label', 'Quitar foto');
                btnDel.onclick = () => {
                    archivos.splice(idx, 1);
                    actualizarInputReal();
                    renderPreviews();
                };

                wrapper.appendChild(btnDel);
                previewBox.appendChild(wrapper);
            });
        }

        // Sube una foto individual de inmediato. No bloquea la UI:
        // la miniatura ya se ve al instante, y el estado se actualiza
        // solo cuando la petición termina (éxito o fallo).
        async function subirInmediato(item) {
            if (!orderIdInput || !orderIdInput.value) {
                item.fallo = true;
                renderPreviews();
                return;
            }

            item.subiendo = true;
            renderPreviews();

            try {
                const fd = new FormData();
                fd.append('order_id', orderIdInput.value);
                fd.append('tipo_evidencia', tipoEvidencia);
                fd.append('foto', item.file);

                const resp = await fetch('/chofer/subir_foto_inmediata', {
                    method: 'POST',
                    body: fd
                });
                const data = await resp.json().catch(() => ({ success: false }));

                item.subida = !!data.success;
                item.fallo = !data.success;
            } catch (err) {
                // Sin conexión, tab en background matado a medias, etc.
                item.subida = false;
                item.fallo = true;
            } finally {
                item.subiendo = false;
                actualizarInputReal();
                renderPreviews();
            }
        }

        function agregarArchivos(fileList) {
            const nuevos = Array.from(fileList).map(file => ({
                file, subida: false, subiendo: false, fallo: false
            }));
            archivos = archivos.concat(nuevos);
            actualizarInputReal();
            renderPreviews();

            // Dispara la subida de cada foto nueva de inmediato, en paralelo.
            nuevos.forEach(item => subirInmediato(item));
        }

        // Captura con cámara: un archivo a la vez, se va acumulando
        if (captureInput) {
            captureInput.addEventListener('change', (e) => {
                if (e.target.files && e.target.files.length) {
                    agregarArchivos(e.target.files);
                }
                captureInput.value = ''; // permite volver a capturar de inmediato
            });
        }

        // Selección desde galería: pueden venir varios de golpe
        galleryInput.addEventListener('change', (e) => {
            if (e.target.files && e.target.files.length) {
                agregarArchivos(e.target.files);
            }
        });

        return {
            getCount: () => archivos.length + ((window.fotosPreviasCount && window.fotosPreviasCount[previasKey]) || 0)
        };
    }

    const managerFactura = initMultiPhoto({
        captureId: 'capture_factura',
        galleryId: 'fotos_factura_input',
        previewId: 'preview_factura',
        tipoEvidencia: 'FOTO_FACTURA',
        previasKey: 'factura'
    });

    const managerEntrega = initMultiPhoto({
        captureId: 'capture_entrega',
        galleryId: 'fotos_entrega_input',
        previewId: 'preview_entrega',
        tipoEvidencia: 'FOTO_ENTREGA',
        previasKey: 'entrega'
    });

    const managerIncidencia = initMultiPhoto({
        captureId: 'capture_incidencia',
        galleryId: 'fotos_incidencia_input',
        previewId: 'preview_incidencia',
        tipoEvidencia: 'FOTO_INCIDENCIA',
        previasKey: 'incidencia'
    });

    // ==========================================
    // 2.1 BORRAR UNA FOTO YA GUARDADA EN EL SERVIDOR
    //     (las que se pintaron con Jinja en *_previas,
    //     no las que están en el array "archivos" de arriba)
    // ==========================================
    window.eliminarFotoServidor = function (evidenciaId, previasKey) {
        if (!confirm("¿Seguro que deseas eliminar esta foto ya guardada?")) return;

        fetch(`/chofer/borrar_foto/${evidenciaId}`, { method: 'POST' })
            .then(res => res.json())
            .then(data => {
                if (data.success) {
                    if (window.fotosPreviasCount && typeof window.fotosPreviasCount[previasKey] === 'number') {
                        window.fotosPreviasCount[previasKey] = Math.max(0, window.fotosPreviasCount[previasKey] - 1);
                    }
                    const el = document.getElementById(`foto-guardada-${evidenciaId}`);
                    if (el) {
                        el.style.transition = 'opacity 0.2s, transform 0.2s';
                        el.style.opacity = '0';
                        el.style.transform = 'scale(0.85)';
                        setTimeout(() => el.remove(), 200);
                    }
                } else {
                    alert(data.mensaje || "No se pudo eliminar la foto del servidor.");
                }
            })
            .catch(() => alert("Error de conexión al intentar eliminar la foto."));
    };

    // ==========================================
    // 3. VALIDACIÓN DEL FORMULARIO
    // ==========================================
    const formEntregaEl = document.getElementById('form-entrega');
    if (formEntregaEl) {
        formEntregaEl.onsubmit = (e) => {
            // Validación de firma (solo si existiera #pizarra en esta vista)
            if (canvas) {
                const vacio = document.createElement('canvas');
                vacio.width = canvas.width;
                vacio.height = canvas.height;

                if (canvas.toDataURL() === vacio.toDataURL()) {
                    e.preventDefault();
                    alert("⚠️ Por favor, el cliente debe firmar antes de finalizar.");
                    return;
                }
                const inputFirma = document.getElementById('firma_img');
                if (inputFirma) inputFirma.value = canvas.toDataURL('image/png');
            }

            // Validación de fotos obligatorias
            if (managerFactura.getCount() === 0) {
                e.preventDefault();
                alert("⚠️ Agrega al menos una foto de la factura firmada.");
                return;
            }
            if (managerEntrega.getCount() === 0) {
                e.preventDefault();
                alert("⚠️ Agrega al menos una foto del paquete entregado.");
                return;
            }

            // Si el switch de incidencia está activo, exige texto o foto
            const switchIncidencia = document.getElementById('switch-incidencia');
            if (switchIncidencia && switchIncidencia.checked) {
                const textarea = document.querySelector('#incidencia-wrapper textarea[name="incidencias"]');
                const hayTexto = textarea && textarea.value.trim().length > 0;
                const hayFoto = managerIncidencia.getCount() > 0;

                if (!hayTexto && !hayFoto) {
                    e.preventDefault();
                    alert("⚠️ Describe la incidencia o agrega al menos una foto.");
                    return;
                }
            }
        };
    }

    // ==========================================
    // 4. SWITCH DE INCIDENCIAS
    // ==========================================
    const switchIncidencia = document.getElementById('switch-incidencia');
    const incidenciaWrapper = document.getElementById('incidencia-wrapper');

    if (switchIncidencia && incidenciaWrapper) {
        switchIncidencia.addEventListener('change', () => {
            const mostrar = switchIncidencia.checked;
            incidenciaWrapper.style.display = mostrar ? 'block' : 'none';
            if (!mostrar) {
                // Limpiar texto si se oculta (las fotos ya capturadas se conservan
                // en memoria hasta que el usuario las borre manualmente o recargue)
                const textarea = incidenciaWrapper.querySelector('textarea');
                if (textarea) textarea.value = '';
            }
        });
    }

    // ==========================================
    // 5. SERVICE WORKER
    // ==========================================
    if ('serviceWorker' in navigator) {
        window.addEventListener('load', () => {
            navigator.serviceWorker.register('../static/js/sw.js')
                .then(registration => {
                    console.log('ServiceWorker registrado con éxito en el scope:', registration.scope);
                })
                .catch(error => {
                    console.log('Error al registrar el ServiceWorker:', error);
                });
        });
    }
});