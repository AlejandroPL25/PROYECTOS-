// --- FUNCIÓN DE SONIDO COMPARTIDA ---
function hacerSonarAlerta() {
    try {
        const ctx = new (window.AudioContext || window.webkitAudioContext)();
        const osc = ctx.createOscillator();
        const gain = ctx.createGain();
        osc.connect(gain);
        gain.connect(ctx.destination);
        osc.type = 'sawtooth';
        osc.frequency.setValueAtTime(150, ctx.currentTime);
        gain.gain.setValueAtTime(0.1, ctx.currentTime);
        osc.start();
        osc.stop(ctx.currentTime + 0.3);
    } catch(e) {}
}

// --- AVISO SONORO DE SUB-CAJA PARCIAL (abierta, sin cerrar) ---
// Doble beep distinto de hacerSonarAlerta() para no confundirse con
// las alertas de error. Suena cada AVISO_SUBCAJA_SEGUNDOS mientras el
// operador siga registrando dentro de una sub-caja que aún no se ha
// cerrado, para que no la deje abierta por error.
const AVISO_SUBCAJA_SEGUNDOS = 90; // ajustar aquí el "cada x tiempo"

function sonarAvisoSubcajaParcial() {
    try {
        const ctx = new (window.AudioContext || window.webkitAudioContext)();
        const ahora = ctx.currentTime;
        [0, 0.18].forEach((delay, i) => {
            const osc = ctx.createOscillator();
            const gain = ctx.createGain();
            osc.type = 'sine';
            osc.frequency.value = i === 0 ? 880 : 660;
            gain.gain.setValueAtTime(0.001, ahora + delay);
            gain.gain.exponentialRampToValueAtTime(0.25, ahora + delay + 0.02);
            gain.gain.exponentialRampToValueAtTime(0.001, ahora + delay + 0.16);
            osc.connect(gain).connect(ctx.destination);
            osc.start(ahora + delay);
            osc.stop(ahora + delay + 0.2);
        });
    } catch (e) {
        console.warn('No se pudo reproducir el aviso de sub-caja:', e);
    }
}

document.addEventListener("DOMContentLoaded", function () {
    const config = window.CronometroConfig;
    if (!config || !config.esSubcaja || config.surtidoFinalizado) return;

    setInterval(sonarAvisoSubcajaParcial, AVISO_SUBCAJA_SEGUNDOS * 1000);
});

// --- FUNCIÓN PRINCIPAL DE ESCANEO A GRANEL ---
function contarEscaneos() {
    const textarea = document.getElementById('textareaSerie');
    const counter = document.getElementById('scanCounter');
    
    let count = 0;
    let seriesEscaneadas = new Set(); 
    let rawItemsValidos = []; 
    let encontroDuplicado = false;
    let serieDuplicada = "";
    let rangoExcedido = false; 
    let encontroUPC = false;
    let upcErroneo = "";

    // NUEVA REPARACIÓN PARA HANDHELDS
    // Las handhelds suelen meter un "Enter" (\n) invisible antes o después de ciertas palabras en los QRs.
    // Esto busca "TO", "-" o "'" y "sube" el texto de la línea de abajo para mantener el rango intacto.
    let textoPreProcesado = textarea.value.toUpperCase();
    textoPreProcesado = textoPreProcesado.replace(/\s+(TO|-|')/g, ' $1'); // Elimina Enters antes del separador
    textoPreProcesado = textoPreProcesado.replace(/(TO|-|')\s+/g, '$1 '); // Elimina Enters después del separador
    // Elimina las variaciones problemáticas del prefijo SN (SN:, SNÑ, S NÑ, SN :) generadas por teclados en español
    textoPreProcesado = textoPreProcesado.replace(/S\s*\/?\s*N[\s:Ñ]*/g, '');
    // FIN DE REPARACIÓN 

    // 🔧 FIX CRÍTICO: la reparación de arriba solo vivía en esta variable local,
    // nunca se guardaba de vuelta en el textarea. Eso significaba que el contador
    // en pantalla podía verse "bien" pero el <form> seguía enviando el texto CRUDO
    // (con el salto de línea de la handheld todavía metido en medio del rango),
    // y el backend terminaba registrando solo 2 series en vez de expandir el rango.
    // Ahora sí sincronizamos el valor visible/enviado con el texto reparado.
    if (textarea.value !== textoPreProcesado) {
        textarea.value = textoPreProcesado;
    }

    // Separamos el texto por saltos de línea para procesar bloque por bloque
    let lineas = textoPreProcesado.split(/[\n\r]+/);
    
    for (let i = 0; i < lineas.length; i++) {
        let lineaOriginal = lineas[i].trim();
        if (lineaOriginal === "") continue;

        let itemsExpandidos = [];

        // 1. Limpieza clonada del "Súper Extractor" de Python (Regla de contiguos eliminada)
        //
        // BUGFIX: antes se usaba /FROM|TO/ig, que reemplazaba CUALQUIER aparición de
        // "TO" por un espacio, incluso pegado a letras dentro de un código real
        // (ej: "AUTOMOTRIZ55" se partía en "AU" + "MOTRIZ55"). Ahora solo tratamos
        // "TO" como separador cuando NO está pegado a otra letra (los dígitos sí
        // pueden estar pegados sin problema, que es el caso típico de la handheld).
        let lineaLimpia = lineaOriginal.replace(/FROM|(?<![A-Z])TO(?![A-Z])/gi, ' ');
        let partes = lineaLimpia.split(/[\s\-',]+/).filter(p => p.trim() !== "");

        // 2. Detección de Rango (Si quedaron 2 partes y había un separador original)
        //
        // Igual que en el backend: las series que se guardan son SIEMPRE números
        // puros, así que aquí también descartamos cualquier prefijo de letras al
        // expandir el rango (antes se conservaba con "prefijo + num...", ahora
        // solo queda el número), para que el contador coincida con lo que
        // realmente se va a registrar.
        if (/((?<![A-Z])TO(?![A-Z])|-|')/i.test(lineaOriginal) && partes.length === 2) {
            let matchInicio = partes[0].match(/(\d+)$/);
            let matchFin = partes[1].match(/(\d+)$/);

            if (matchInicio && matchFin) {
                let inicioNum = BigInt(matchInicio[1]);
                let finNum = BigInt(matchFin[1]);
                let ancho = matchInicio[1].length;

                if (inicioNum <= finNum) {
                    if ((finNum - inicioNum) > 500n) {
                        rangoExcedido = true;
                        break;
                    }
                    for (let num = inicioNum; num <= finNum; num++) {
                        itemsExpandidos.push(num.toString().padStart(ancho, '0'));
                    }
                } else {
                    itemsExpandidos.push(...partes); // Rango inverso o inválido
                }
            } else {
                itemsExpandidos.push(...partes);
            }
        } else {
            // 3. Lista Normal (espacios, comas, tabs o un solo código largo)
            itemsExpandidos.push(...partes);
        }

        // --- VALIDACIÓN DE DUPLICADOS Y UPCS EN TIEMPO REAL ---
        for (let item of itemsExpandidos) {
            // Igual que en el backend: nos quedamos solo con la parte numérica
            // final del código, descartando cualquier letra de prefijo.
            let matchNumero = item.match(/(\d+)$/);
            let itemLimpio = matchNumero ? matchNumero[1] : "";

            if (itemLimpio === "") continue;

            if (seriesEscaneadas.has(itemLimpio)) {
                encontroDuplicado = true;
                serieDuplicada = itemLimpio;
                break;
            } else if (window.validUPCs && window.validUPCs.has(itemLimpio)) {
                encontroUPC = true;
                upcErroneo = lineaOriginal; // Mostramos la línea que disparó el error
                break;
            } else {
                seriesEscaneadas.add(itemLimpio);
                count++;
            }
        }

        if (encontroDuplicado || encontroUPC || rangoExcedido) break;
        
        // Conservamos la línea tal cual la escribió el operador si fue válida
        rawItemsValidos.push(lineaOriginal);
    }

    // --- BLOQUE DE ALERTAS ORIGINAL ---
    if (rangoExcedido) {
        textarea.value = rawItemsValidos.length > 0 ? rawItemsValidos.join('\n') + '\n' : '';
        let warningDiv = document.getElementById('alertaDuplicado');
        if (!warningDiv) {
            warningDiv = document.createElement('div');
            warningDiv.id = 'alertaDuplicado';
            warningDiv.className = 'alert alert-danger py-2 px-3 mb-2 shadow-sm d-flex align-items-center';
            textarea.parentNode.insertBefore(warningDiv, textarea);
        }
        warningDiv.innerHTML = '<i class="bi bi-shield-x fs-5 me-2"></i><div><strong>¡Alerta de Seguridad!</strong><br>El rango escaneado es demasiado grande y podría congelar la computadora. Se ha bloqueado.</div>';
        warningDiv.style.display = 'flex';
        textarea.classList.add('border-danger', 'bg-danger-subtle');
        setTimeout(() => { warningDiv.style.display = 'none'; textarea.classList.remove('border-danger', 'bg-danger-subtle'); }, 5000); 
        return; 
    }

    if (encontroUPC) {
        textarea.value = rawItemsValidos.length > 0 ? rawItemsValidos.join('\n') + '\n' : '';
        let warningDiv = document.getElementById('alertaDuplicado');
        if (!warningDiv) {
            warningDiv = document.createElement('div');
            warningDiv.id = 'alertaDuplicado';
            warningDiv.className = 'alert alert-danger py-2 px-3 mb-2 shadow-sm d-flex align-items-center';
            warningDiv.style.fontSize = '0.9rem';
            textarea.parentNode.insertBefore(warningDiv, textarea);
        }
        warningDiv.innerHTML = '<i class="bi bi-upc fs-5 me-2"></i><div><strong>¡Código Incorrecto!</strong><br>Escaneaste el UPC <code>' + upcErroneo + '</code> adentro del escaneo de Series. Ha sido borrado.</div>';
        warningDiv.style.display = 'flex';
        textarea.classList.add('border-danger', 'bg-danger-subtle');
        setTimeout(() => { warningDiv.style.display = 'none'; textarea.classList.remove('border-danger', 'bg-danger-subtle'); }, 4000); 
        hacerSonarAlerta();
        return; 
    }

    if (encontroDuplicado) {
        textarea.value = rawItemsValidos.length > 0 ? rawItemsValidos.join('\n') + '\n' : '';
        let warningDiv = document.getElementById('alertaDuplicado');
        if (!warningDiv) {
            warningDiv = document.createElement('div');
            warningDiv.id = 'alertaDuplicado';
            warningDiv.className = 'alert alert-danger py-2 px-3 mb-2 shadow-sm d-flex align-items-center';
            warningDiv.style.fontSize = '0.9rem';
            textarea.parentNode.insertBefore(warningDiv, textarea);
        }
        warningDiv.innerHTML = '<i class="bi bi-exclamation-octagon-fill fs-5 me-2"></i><div><strong>¡Serie repetida bloqueada!</strong><br>El código <code>' + serieDuplicada + '</code> ya estaba en la lista.</div>';
        warningDiv.style.display = 'flex';
        textarea.classList.add('border-danger', 'bg-danger-subtle');
        setTimeout(() => { warningDiv.style.display = 'none'; textarea.classList.remove('border-danger', 'bg-danger-subtle'); }, 4000); 
        hacerSonarAlerta();
    } 

    if (count === 0) {
        counter.textContent = '0 escaneados';
        counter.className = 'badge bg-secondary rounded-pill px-3 shadow-sm';
    } else {
        counter.textContent = count + ' escaneados';
        counter.className = 'badge bg-primary rounded-pill px-3 shadow-sm';
    }

    const orderIdGuardado = "{{ order_id }}";
    const cajaIdGuardado = "{{ caja['id'] }}";
    
    if (orderIdGuardado && cajaIdGuardado && !textarea.disabled) {
        const storageKey = 'borrador_' + orderIdGuardado + '_' + cajaIdGuardado;
        localStorage.setItem(storageKey, textarea.value); 
    }
}

// --- FUNCIONES DE UI ORIGINALES ---
function updateModeUI() {
    const mode = document.getElementById('regMode').value;
    localStorage.setItem('modoRegistroGuardado', mode);
    
    const qtyGroup = document.getElementById('qtyGroup');
    const label = document.getElementById('serieLabel');
    const singleContainer = document.getElementById('singleInputContainer');
    const multipleContainer = document.getElementById('multipleInputContainer');
    const inputSerie = document.getElementById('inputSerie');
    const textareaSerie = document.getElementById('textareaSerie');
    const inputUpc = document.getElementById('inputUpc'); 

    if (mode === 'range') {
        qtyGroup.style.display = 'block';
        label.innerHTML = 'Serie Inicial (Rango)';
        singleContainer.style.display = 'block';
        multipleContainer.style.display = 'none';
        inputSerie.disabled = false;
        textareaSerie.disabled = true;
    } else if (mode === 'multiple') {
        qtyGroup.style.display = 'none';
        singleContainer.style.display = 'none';
        multipleContainer.style.display = 'block';
        inputSerie.disabled = true;     
        textareaSerie.disabled = false; 
        document.getElementsByName('cantidad')[0].value = 1;
        contarEscaneos(); 
    } else { 
        qtyGroup.style.display = 'none';
        label.innerHTML = 'Escanear los códigos de serie';
        singleContainer.style.display = 'block';
        multipleContainer.style.display = 'none';
        inputSerie.disabled = false;
        textareaSerie.disabled = true;
        document.getElementsByName('cantidad')[0].value = 1;
    }

    if (inputUpc && !inputUpc.disabled) {
        inputUpc.focus();
    }
}

function habilitarEscaneoLibre() {
    const select = document.getElementById('cajaSelectLibre');
    const inputSerie = document.getElementById('inputSerie');
    const textareaSerie = document.getElementById('textareaSerie');
    const inputUpc = document.getElementById('inputUpc');
    const btnRegistrar = document.getElementById('btnRegistrar');
    
    //  Seleccionamos el dropdown de Modos de Registro
    const regModeSelect = document.getElementById('regMode'); 
    
    if (select) {
        if (select.value !== "") {
            
            // --- VALIDAR SI ES EMPAQUE ORIGINAL ---
            const selectedOption = select.options[select.selectedIndex];
            const esOriginal = selectedOption.getAttribute('data-original') === '1';

            if (esOriginal) {
                // Forzamos "Individual" y bloqueamos el selector para que no lo puedan cambiar
                regModeSelect.value = 'single';
                regModeSelect.disabled = true;
                updateModeUI(); // Llamamos a tu función para que ajuste la pantalla
            } else {
                // Si eligen una caja normal, desbloqueamos el selector
                regModeSelect.disabled = false;
            }

            const mode = regModeSelect.value;
            if (mode === 'multiple') {
                textareaSerie.disabled = false;
            } else {
                inputSerie.disabled = false;
            }
            
            inputUpc.disabled = false;
            btnRegistrar.disabled = false;
            inputUpc.focus();
        } else {
            // Si regresan al valor vacío "-- Selecciona --"
            if(regModeSelect) regModeSelect.disabled = false; 
            inputSerie.disabled = true;
            if(textareaSerie) textareaSerie.disabled = true;
            inputUpc.disabled = true;
            btnRegistrar.disabled = true;
        }
    }
}

// --- IMPRESIÓN Y PROTECCIÓN DE SALIDA OPTIMIZADA ---
document.addEventListener("DOMContentLoaded", function() {
    const printId = window.CronometroConfig ? window.CronometroConfig.printPdfId : null;

    // Solo abrimos la ventana de packing_slip_dentro
    if (printId && printId !== "None" && printId !== "") {
        
        window.open(`/operador/imprimir_packing_slip_dentro/${printId}`, 'VentanaImpresionDentro', 'width=800,height=650,toolbar=no,menubar=no,scrollbars=yes,resizable=yes,left=100,top=100');
        // 🏷️ Etiqueta Zebra: se dispara para CUALQUIER unidad que se cierre
        // (pallet padre, caja padre o caja hija dentro de un pallet)
        fetch(`/operador/api/imprimir_etiqueta_zebra/${printId}`, { credentials: 'same-origin' })
        .then(res => res.json())
        .then(data => {
            if (data.status !== 'success') {
                console.warn('⚠️ Etiqueta Zebra:', data.message);
            }
        })
        .catch(err => console.error('Error al imprimir etiqueta Zebra:', err));
        // Limpiamos la URL para evitar re-impresiones accidentales
        const url = new URL(window.location);
        url.searchParams.delete('print_pdf_id');
        window.history.replaceState({}, '', url);
        
        if (window.CronometroConfig) {
            window.CronometroConfig.printPdfId = null;
        }
    }
});

let salidaAutorizada = false;
let formEnviado = false; // Candado anti-doble-click / anti-doble-Enter

document.querySelectorAll('form').forEach(form => {
    form.addEventListener('submit', function(e) {
        // Si este formulario ya se envió una vez, bloqueamos cualquier envío duplicado
        // (doble clic, doble Enter de la pistola, doble tap en pantalla táctil)
        if (formEnviado) {
            e.preventDefault();
            return false;
        }
        formEnviado = true;
        salidaAutorizada = true;

        // Deshabilita visualmente el botón para que el operador vea que ya se procesó
        const btn = this.querySelector('button[type="submit"], input[type="submit"]');
        if (btn) {
            btn.disabled = true;
            btn.dataset.textoOriginal = btn.innerHTML;
            btn.innerHTML = '<span class="spinner-border spinner-border-sm me-1"></span> Guardando...';
        }

        if (this.action.includes('insert_new_series')) {
            const orderIdGuardado = "{{ order_id }}";
            const cajaIdGuardado = "{{ caja['id'] }}";
            if (orderIdGuardado && cajaIdGuardado) {
                const storageKey = 'borrador_' + orderIdGuardado + '_' + cajaIdGuardado;
                localStorage.removeItem(storageKey);
            }
        }
    });
});

// AQUÍ ESTÁ EL CAMBIO PRINCIPAL: SE QUITÓ EL SECUESTRO DEL FORMULARIO
document.querySelectorAll('form').forEach(form => {
    form.addEventListener('submit', function(e) {
        salidaAutorizada = true;

        if (this.action.includes('insert_new_series')) {
            const orderIdGuardado = "{{ order_id }}";
            const cajaIdGuardado = "{{ caja['id'] }}";
            if (orderIdGuardado && cajaIdGuardado) {
                const storageKey = 'borrador_' + orderIdGuardado + '_' + cajaIdGuardado;
                localStorage.removeItem(storageKey);
            }
        }
    });
});

document.querySelectorAll('.btn-salida').forEach(btn => {
    btn.addEventListener('click', function() {
        salidaAutorizada = true;
    });
});

document.querySelectorAll('.btn-salida, .btn-link').forEach(btn => {
    btn.addEventListener('click', function() { salidaAutorizada = true; });
});

window.addEventListener('beforeunload', function (e) {
    const textarea = document.getElementById('textareaSerie');
    const estaVacio = textarea ? textarea.value.trim() === "" : true;

    if (!salidaAutorizada && !estaVacio) {
        e.preventDefault();
        e.returnValue = 'Tienes cambios sin guardar. ¿Seguro que quieres salir?';
        return e.returnValue;
    }
});

// --- CARGA PRINCIPAL DEL DOCUMENTO Y ESCUDOS DE DOBLE VÍA ---
document.addEventListener("DOMContentLoaded", function() {
    const textareaSerie = document.getElementById('textareaSerie');
    
    // INICIO DE LO NUEVO: INTERCEPTAR TABULADOR EN TEXTAREA (LOTE A GRANEL)
    if (textareaSerie) {
        textareaSerie.addEventListener('keydown', function(e) {
            if (e.key === 'Tab' || e.keyCode === 9) {
                e.preventDefault(); // Evita que salte a otro campo
                
                const start = this.selectionStart;
                const end = this.selectionEnd;
                const text = this.value;
                
                // Cambia el tabulador por un salto de línea
                this.value = text.substring(0, start) + '\n' + text.substring(end);
                this.selectionStart = this.selectionEnd = start + 1;
                
                // Actualiza el conteo
                if (typeof contarEscaneos === 'function') {
                    contarEscaneos();
                }
            }
        });
    }
    // FIN DE LO NUEVO

    const orderIdGuardado = "{{ order_id }}";
    const cajaIdGuardado = "{{ caja['id'] }}";
    
    if (textareaSerie && orderIdGuardado && cajaIdGuardado) {
        const storageKey = 'borrador_' + orderIdGuardado + '_' + cajaIdGuardado;
        const borradorGuardado = localStorage.getItem(storageKey);
        if (borradorGuardado) {
            textareaSerie.value = borradorGuardado;
        }
    }

    const modoGuardado = localStorage.getItem('modoRegistroGuardado');
    const selectMode = document.getElementById('regMode');
    if (modoGuardado && selectMode) {
        selectMode.value = modoGuardado; 
    }
    
    updateModeUI(); 

    const inputUpc = document.getElementById('inputUpc');
    if (inputUpc) {
        inputUpc.value = ""; 
        if (!inputUpc.disabled) {
            inputUpc.focus();
        }
    }

    habilitarEscaneoLibre();
    renovarSesion();

    const rawData = '{{ upcs_pedido | map(attribute="upc") | list | tojson | safe }}';
    window.validUPCs = new Set(JSON.parse(rawData));

    const inputUpcElement = document.getElementById('inputUpc');
    if (inputUpcElement) {
        
        function validarUPC() {
            const scannedVal = inputUpcElement.value.trim().toUpperCase();
            if (scannedVal === "") return;

            let tieneError = false;
            let titulo = "";
            let mensaje = "";

            if (!window.validUPCs.has(scannedVal)) {
                tieneError = true;
                titulo = '¡Código Incorrecto!';
                mensaje = 'El UPC <code>' + scannedVal + '</code> no pertenece a esta unidad.';
            } 
            else if (window.upcsFaltantes[scannedVal] <= 0) {
                tieneError = true;
                titulo = '¡Artículo Completo!';
                mensaje = 'El producto <code>' + scannedVal + '</code> ya fue surtido por completo en este pedido.';
            }

            if (tieneError) {
                let warningDiv = document.getElementById('alertaUpcInvalido');
                if (!warningDiv) {
                    warningDiv = document.createElement('div');
                    warningDiv.id = 'alertaUpcInvalido';
                    warningDiv.className = 'alert alert-danger py-2 px-3 mt-2 shadow-sm d-flex align-items-center';
                    warningDiv.style.fontSize = '0.9rem';
                    inputUpcElement.parentNode.appendChild(warningDiv);
                }
                warningDiv.innerHTML = '<i class="bi bi-upc-scan fs-5 me-2"></i><div><strong>' + titulo + '</strong><br>' + mensaje + '</div>';
                warningDiv.style.display = 'flex';
                inputUpcElement.classList.add('border-danger', 'bg-danger-subtle');
                inputUpcElement.value = ''; 
                hacerSonarAlerta();
                
                setTimeout(() => { 
                    warningDiv.style.display = 'none'; 
                    inputUpcElement.classList.remove('border-danger', 'bg-danger-subtle'); 
                    inputUpcElement.focus();
                }, 4000);
            } else {
                const mode = document.getElementById('regMode') ? document.getElementById('regMode').value : '';
                if (mode === 'multiple') {
                    document.getElementById('textareaSerie').focus();
                } else {
                    document.getElementById('inputSerie').focus();
                }
            }
        }

        inputUpcElement.addEventListener('keydown', function(e) {
            if (e.key === 'Enter' || e.keyCode === 13) {
                e.preventDefault(); 
                validarUPC();       
            }
        });

        inputUpcElement.addEventListener('change', function() {
            validarUPC();
        });
    }

    const inputSerieElement = document.getElementById('inputSerie');
    if (inputSerieElement) {
        
        // 🔥 INICIO DE LO NUEVO: INTERCEPTAR TABULADOR EN INPUT INDIVIDUAL 🔥
        inputSerieElement.addEventListener('keydown', function(e) {
            if (e.key === 'Tab' || e.keyCode === 9) {
                e.preventDefault(); 
                const start = this.selectionStart;
                const end = this.selectionEnd;
                // En modo individual, lo cambia por un espacio normal
                this.value = this.value.substring(0, start) + ' ' + this.value.substring(end);
                this.selectionStart = this.selectionEnd = start + 1;
            }
        });
        // 🔥 FIN DE LO NUEVO 🔥

        inputSerieElement.addEventListener('change', function() {
            let scannedVal = this.value.trim().toUpperCase();
            let matchSN = scannedVal.match(/S\/?N(.*)/i);
            if (matchSN) { scannedVal = matchSN[1]; }
            scannedVal = scannedVal.replace(/^[^A-Z0-9]+/i, '');
            this.value = scannedVal; 

            if (scannedVal !== "" && window.validUPCs.has(scannedVal)) {
                let warningDiv = document.getElementById('alertaSerieInvalida');
                if (!warningDiv) {
                    warningDiv = document.createElement('div');
                    warningDiv.id = 'alertaSerieInvalida';
                    warningDiv.className = 'alert alert-danger py-2 px-3 mt-2 shadow-sm d-flex align-items-center';
                    warningDiv.style.fontSize = '0.9rem';
                    this.parentNode.appendChild(warningDiv);
                }
                warningDiv.innerHTML = '<i class="bi bi-upc fs-5 me-2"></i><div><strong>¡Código Incorrecto!</strong><br>Escaneaste el UPC <code>' + scannedVal + '</code> en el campo donde van las Series.</div>';
                warningDiv.style.display = 'flex';
                this.classList.add('border-danger', 'bg-danger-subtle');
                this.value = ''; 
                hacerSonarAlerta();
                setTimeout(() => { warningDiv.style.display = 'none'; this.classList.remove('border-danger', 'bg-danger-subtle'); }, 4000);
            }
        });
    }
});

// --- BUSCADOR Y PAGINACIÓN INSTANTÁNEA EN MEMORIA ---
document.addEventListener("DOMContentLoaded", function() {
    const tbody = document.getElementById('cuerpoTablaRegistros');
    const buscador = document.getElementById('buscadorTabla');
    
    // Elementos de paginación
    const btnAnterior = document.getElementById('btnPagAnterior');
    const btnSiguiente = document.getElementById('btnPagSiguiente');
    const infoPaginacion = document.getElementById('infoPaginacion');
    const contenedorPaginacion = document.getElementById('contenedorPaginacion');
    
    // Variables de estado
    let paginaActual = 1;

    // Cantidad de registros por página, según el ancho de pantalla:
    // PC/tablet (>=768px) = 30 registros | Móvil (<768px) = 15 registros
    function obtenerRegistrosPorPagina() {
        return window.innerWidth < 768 ? 15 : 30;
    }
    let registrosPorPagina = obtenerRegistrosPorPagina();

    let datosFiltrados = window.registrosTotales || [];

    // Función principal para renderizar la tabla
    function renderizarTabla() {
        if (!tbody) return;
        
        tbody.innerHTML = '';
        
        // 1. Mostrar estado vacío si no hay datos
        if (datosFiltrados.length === 0) {
            tbody.innerHTML = `
                <tr>
                    <td colspan="6" class="py-5 text-muted">
                        <i class="bi bi-inbox fs-2 text-light d-block mb-2"></i>
                        No se encontraron registros...
                    </td>
                </tr>`;
            contenedorPaginacion.style.display = 'none';
            return;
        }

        // 2. Lógica matemática de paginación
        const totalPaginas = Math.ceil(datosFiltrados.length / registrosPorPagina);
        if (paginaActual > totalPaginas) paginaActual = totalPaginas;
        if (paginaActual < 1) paginaActual = 1;

        const inicio = (paginaActual - 1) * registrosPorPagina;
        const fin = inicio + registrosPorPagina;
        const registrosPagina = datosFiltrados.slice(inicio, fin);

        // 3. Dibujar filas
        const orderId = window.CronometroConfig ? window.CronometroConfig.orderId : '';
        
        registrosPagina.forEach(r => {
            const tr = document.createElement('tr');
            tr.classList.add(r.es_pallet ? 'row-pallet' : 'row-caja');
            
            // Colores de pallet o caja
            const badgeContenedor = r.es_pallet 
                ? `<span class="badge bg-success-subtle text-success border border-success rounded-pill px-3">Pallet #${r.numero_caja}</span>`
                : `<span class="badge bg-light text-dark border rounded-pill px-3 shadow-sm">Caja #${r.numero_caja}</span>`;
            
            // Colores de estatus
            const colorStatus = r.status === 'Surtido' ? 'success' : 'danger';
            
            // data-label: usado por el CSS para convertir cada fila en
            // una tarjeta legible en celular (ver sección 3b del CSS).
            tr.innerHTML = `
                <td class="text-center fw-semibold" data-label="SKU">${r.sku}</td>
                <td class="text-muted fw-semibold" data-label="UPC">${r.upc}</td>
                <td data-label="Serie"><code class="text-primary bg-primary-subtle px-2 py-1 rounded fw-bold fs-6">${r.series_code}</code></td>
                <td class="text-truncate text-start" title="${r.name_product}" data-label="Artículo">
                    <span class="text-dark fw-medium" style="font-size: 0.9rem;">${r.name_product}</span>
                </td>
                <td data-label="Contenedor">${badgeContenedor}</td>
                <td data-label="Estatus">
                    <div class="d-inline-flex align-items-center bg-${colorStatus}-subtle text-${colorStatus} px-2 py-1 rounded-pill fw-bold" style="font-size: 0.8rem;">
                        <i class="bi bi-circle-fill me-1" style="font-size: 0.5rem;"></i>${r.status}
                    </div>
                </td>
                <td data-label="Acción">
                    <a href="/operador/api/actualizar_registro?order_id=${orderId}&series_code=${r.series_code}" 
                       class="btn btn-sm btn-light border shadow-sm rounded-circle" title="Editar registro" style="width: 32px; height: 32px; display: inline-flex; justify-content: center; align-items: center;">
                        <i class="bi bi-pencil-square text-primary"></i>
                    </a>
                </td>
            `;
            tbody.appendChild(tr);
        });

        // 4. Actualizar controles
        contenedorPaginacion.style.display = totalPaginas > 1 ? 'flex' : 'none';
        infoPaginacion.textContent = `Página ${paginaActual} de ${totalPaginas} (${datosFiltrados.length} en total)`;
        
        btnAnterior.classList.toggle('disabled', paginaActual === 1);
        btnSiguiente.classList.toggle('disabled', paginaActual === totalPaginas);
    }

    // EVENTOS
    // Al escribir en el buscador, filtra el arreglo maestro y vuelve a la página 1
    if (buscador) {
        buscador.addEventListener('input', function() {
            const termino = this.value.toLowerCase().trim();
            if (termino === "") {
                datosFiltrados = window.registrosTotales;
            } else {
                datosFiltrados = window.registrosTotales.filter(r => 
                    (r.series_code && r.series_code.toLowerCase().includes(termino)) || 
                    (r.name_product && r.name_product.toLowerCase().includes(termino)) ||
                    (r.upc && r.upc.toLowerCase().includes(termino))
                );
            }
            paginaActual = 1;
            renderizarTabla();
        });
    }

    // Clic en anterior
    if (btnAnterior) {
        btnAnterior.addEventListener('click', function(e) {
            e.preventDefault();
            if (paginaActual > 1) {
                paginaActual--;
                renderizarTabla();
            }
        });
    }

    // Clic en siguiente
    if (btnSiguiente) {
        btnSiguiente.addEventListener('click', function(e) {
            e.preventDefault();
            const totalPaginas = Math.ceil(datosFiltrados.length / registrosPorPagina);
            if (paginaActual < totalPaginas) {
                paginaActual++;
                renderizarTabla();
            }
        });
    }

    // Si el usuario redimensiona la ventana o gira el teléfono y esto
    // hace que cambie el límite (15 <-> 30), se re-dibuja la tabla.
    let resizeTimeout;
    window.addEventListener('resize', function() {
        clearTimeout(resizeTimeout);
        resizeTimeout = setTimeout(function() {
            const nuevoLimite = obtenerRegistrosPorPagina();
            if (nuevoLimite !== registrosPorPagina) {
                registrosPorPagina = nuevoLimite;
                paginaActual = 1;
                renderizarTabla();
            }
        }, 200);
    });

    // Render inicial
    renderizarTabla();
});

// LÓGICA DEL POPUP DE REAPERTURA 
function contarEscaneosModal() {
    const textarea = document.getElementById('textareaSerieModal');
    const counter = document.getElementById('scanCounterModal');
    
    if (!textarea || !counter) return;

    let count = 0;
    let seriesEscaneadas = new Set(); 
    let rawItemsValidos = []; 
    let encontroDuplicado = false;
    let serieDuplicada = "";
    let rangoExcedido = false; 
    let encontroUPC = false;
    let upcErroneo = "";

    // Reparación de "Enters" fantasmas de las handhelds
    let textoPreProcesado = textarea.value.toUpperCase();
    textoPreProcesado = textoPreProcesado.replace(/\s+(TO|-|')/g, ' $1');
    textoPreProcesado = textoPreProcesado.replace(/(TO|-|')\s+/g, '$1 ');
    textoPreProcesado = textoPreProcesado.replace(/\bS\s*N[\s:Ñ]*/g, '');

    if (textarea.value !== textoPreProcesado) {
        textarea.value = textoPreProcesado;
    }

    let lineas = textoPreProcesado.split(/[\n\r]+/);
    
    for (let i = 0; i < lineas.length; i++) {
        let lineaOriginal = lineas[i].trim();
        if (lineaOriginal === "") continue;

        let itemsExpandidos = [];

        let lineaLimpia = lineaOriginal.replace(/FROM|(?<![A-Z])TO(?![A-Z])/gi, ' ');
        let partes = lineaLimpia.split(/[\s\-',]+/).filter(p => p.trim() !== "");

        // Detección de rangos
        if (/((?<![A-Z])TO(?![A-Z])|-|')/i.test(lineaOriginal) && partes.length === 2) {
            let matchInicio = partes[0].match(/(\d+)$/);
            let matchFin = partes[1].match(/(\d+)$/);

            if (matchInicio && matchFin) {
                let inicioNum = BigInt(matchInicio[1]);
                let finNum = BigInt(matchFin[1]);
                let ancho = matchInicio[1].length;

                if (inicioNum <= finNum) {
                    if ((finNum - inicioNum) > 500n) {
                        rangoExcedido = true;
                        break;
                    }
                    for (let num = inicioNum; num <= finNum; num++) {
                        itemsExpandidos.push(num.toString().padStart(ancho, '0'));
                    }
                } else {
                    itemsExpandidos.push(...partes); 
                }
            } else {
                itemsExpandidos.push(...partes);
            }
        } else {
            itemsExpandidos.push(...partes);
        }

        // Validación de reglas (UPC y Duplicados)
        for (let item of itemsExpandidos) {
            let matchNumero = item.match(/(\d+)$/);
            let itemLimpio = matchNumero ? matchNumero[1] : "";

            if (itemLimpio === "") continue;

            if (seriesEscaneadas.has(itemLimpio)) {
                encontroDuplicado = true;
                serieDuplicada = itemLimpio;
                break;
            } else if (window.validUPCs && window.validUPCs.has(itemLimpio)) {
                encontroUPC = true;
                upcErroneo = lineaOriginal;
                break;
            } else {
                seriesEscaneadas.add(itemLimpio);
                count++;
            }
        }

        if (encontroDuplicado || encontroUPC || rangoExcedido) break;
        
        rawItemsValidos.push(lineaOriginal);
    }

    // --- MANEJO DE ALERTAS EN EL MODAL ---
    if (rangoExcedido || encontroUPC || encontroDuplicado) {
        textarea.value = rawItemsValidos.length > 0 ? rawItemsValidos.join('\n') + '\n' : '';
        
        let warningDiv = document.getElementById('alertaErrorModal');
        if (!warningDiv) {
            warningDiv = document.createElement('div');
            warningDiv.id = 'alertaErrorModal';
            warningDiv.className = 'alert alert-danger py-2 px-3 mb-2 shadow-sm d-flex align-items-center';
            warningDiv.style.fontSize = '0.9rem';
            textarea.parentNode.insertBefore(warningDiv, textarea);
        }

        if (rangoExcedido) {
            warningDiv.innerHTML = '<i class="bi bi-shield-x fs-5 me-2"></i><div><strong>¡Seguridad!</strong><br>El rango es demasiado grande.</div>';
        } else if (encontroUPC) {
            warningDiv.innerHTML = '<i class="bi bi-upc fs-5 me-2"></i><div><strong>¡Código Incorrecto!</strong><br>Escaneaste el UPC <code>' + upcErroneo + '</code> en las Series. Se ha borrado.</div>';
        } else if (encontroDuplicado) {
            warningDiv.innerHTML = '<i class="bi bi-exclamation-octagon-fill fs-5 me-2"></i><div><strong>¡Serie repetida!</strong><br>El código <code>' + serieDuplicada + '</code> ya está en tu escaneo actual.</div>';
        }

        warningDiv.style.display = 'flex';
        textarea.classList.add('border-danger', 'bg-danger-subtle');
        
        if(typeof hacerSonarAlerta === 'function') hacerSonarAlerta();

        setTimeout(() => { 
            warningDiv.style.display = 'none'; 
            textarea.classList.remove('border-danger', 'bg-danger-subtle'); 
        }, 4000); 
        return; 
    }

    // --- ACTUALIZAR CONTADOR VISUAL ---
    if (count === 0) {
        counter.textContent = '0 escaneados';
        counter.className = 'badge bg-secondary rounded-pill px-3 py-2 shadow-sm fs-6';
    } else {
        counter.textContent = count + ' escaneados';
        counter.className = 'badge bg-success rounded-pill px-3 py-2 shadow-sm fs-6';
    }
}

// Interceptor para el UPC del modal (para evitar que metan series ahí)
document.addEventListener("DOMContentLoaded", function() {
    const upcModal = document.querySelector('input[name="upc"][list="lista_upc_modal"]');
    
    if (upcModal) {
        function validarUPCModal() {
            const scannedVal = upcModal.value.trim().toUpperCase();
            if (scannedVal === "") return;

            let tieneError = false;
            let mensaje = "";

            if (window.validUPCs && !window.validUPCs.has(scannedVal)) {
                tieneError = true;
                mensaje = 'El UPC <code>' + scannedVal + '</code> no pertenece a esta unidad.';
            }

            if (tieneError) {
                let warningDiv = document.getElementById('alertaUpcModal');
                if (!warningDiv) {
                    warningDiv = document.createElement('div');
                    warningDiv.id = 'alertaUpcModal';
                    warningDiv.className = 'alert alert-danger py-2 px-3 mt-2 shadow-sm d-flex align-items-center';
                    warningDiv.style.fontSize = '0.9rem';
                    upcModal.parentNode.appendChild(warningDiv);
                }
                warningDiv.innerHTML = '<i class="bi bi-upc-scan fs-5 me-2"></i><div><strong>¡Incorrecto!</strong><br>' + mensaje + '</div>';
                warningDiv.style.display = 'flex';
                upcModal.classList.add('border-danger', 'bg-danger-subtle');
                upcModal.value = ''; 
                
                if(typeof hacerSonarAlerta === 'function') hacerSonarAlerta();
                
                setTimeout(() => { 
                    warningDiv.style.display = 'none'; 
                    upcModal.classList.remove('border-danger', 'bg-danger-subtle'); 
                    upcModal.focus();
                }, 4000);
            } else {
                // Si el UPC es correcto, salta al textarea gigante
                const textareaModal = document.getElementById('textareaSerieModal');
                if (textareaModal) textareaModal.focus();
            }
        }

        upcModal.addEventListener('keydown', function(e) {
            if (e.key === 'Enter' || e.keyCode === 13) {
                e.preventDefault(); 
                validarUPCModal();       
            }
        });

        upcModal.addEventListener('change', function() {
            validarUPCModal();
        });
    }
});

// 1. Arreglos globales para no bloquear la memoria de la Handheld
    let archivosAntesModal = [];
    let archivosDespuesModal = [];

    // 2. Función global para eliminar la foto al darle clic a la "X"
    window.eliminarFotoRapida = function(tipo, index) {
        if (tipo === 'antes') {
            archivosAntesModal.splice(index, 1);
        } else {
            archivosDespuesModal.splice(index, 1);
        }
        renderizarMiniaturasModal(tipo);
    };

    // 3. Función que dibuja las miniaturas en la pantalla
    function renderizarMiniaturasModal(tipo) {
        const container = document.getElementById(tipo === 'antes' ? 'previewAntes' : 'previewDespues');
        const input = document.getElementById(tipo === 'antes' ? 'fotosAntes' : 'fotosDespues');
        const arrayActual = tipo === 'antes' ? archivosAntesModal : archivosDespuesModal;
        const borderColor = tipo === 'antes' ? 'primary' : 'success';

        container.innerHTML = ''; // Limpiamos la vista anterior
        
        arrayActual.forEach((file, index) => {
            if (file.type.startsWith('image/')) {
                const reader = new FileReader();
                reader.onload = function(e) {
                    const div = document.createElement('div');
                    div.className = 'position-relative d-inline-block m-1';
                    
                    // Dibujamos la imagen y el botón rojo de la "X"
                    div.innerHTML = `
                        <img src="${e.target.result}" class="img-thumbnail shadow-sm border-${borderColor} rounded-3" style="width: 100px; height: 100px; object-fit: cover;">
                        <button type="button" class="btn btn-danger btn-sm position-absolute rounded-circle shadow" 
                                style="top: -8px; right: -8px; width: 24px; height: 24px; padding: 0; display: flex; align-items: center; justify-content: center; z-index: 10;"
                                onclick="eliminarFotoRapida('${tipo}', ${index})">
                            <i class="bi bi-x fw-bold"></i>
                        </button>
                    `;
                    container.appendChild(div);
                };
                reader.readAsDataURL(file);
            }
        });

        // 4. Sincronizamos las fotos que quedaron con el input invisible para Python
        const dt = new DataTransfer();
        arrayActual.forEach(file => dt.items.add(file));
        if(input) input.files = dt.files;
    }

    // 5. Detectar cuando toman nuevas fotos desde la cámara
    document.addEventListener("DOMContentLoaded", function() {
        const inputAntes = document.getElementById('fotosAntes');
        const inputDespues = document.getElementById('fotosDespues');

        if (inputAntes) {
            inputAntes.addEventListener('change', function() {
                // Acumulamos las nuevas fotos sin borrar las anteriores
                const nuevos = Array.from(this.files);
                archivosAntesModal = [...archivosAntesModal, ...nuevos];
                renderizarMiniaturasModal('antes');
            });
        }

        if (inputDespues) {
            inputDespues.addEventListener('change', function() {
                const nuevos = Array.from(this.files);
                archivosDespuesModal = [...archivosDespuesModal, ...nuevos];
                renderizarMiniaturasModal('despues');
            });
        }
    });