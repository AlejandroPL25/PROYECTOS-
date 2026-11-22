// ==========================================
// SCRIPT UNIVERSAL DE CRONÓMETRO Y PROTECCIÓN
// ==========================================
document.addEventListener("DOMContentLoaded", function() {
    
    if (!window.CronometroConfig) return;

    // ==========================================
    // 1. PROTECCIÓN CONTRA CIERRE ACCIDENTAL
    // ==========================================
    let salidaAutorizada = false;
    document.querySelectorAll('form').forEach(form => {
        form.addEventListener('submit', function() { salidaAutorizada = true; });
    });
    document.querySelectorAll('.btn-salida').forEach(btn => {
        btn.addEventListener('click', function() { salidaAutorizada = true; });
    });
    window.addEventListener('beforeunload', function (e) {
        if (!salidaAutorizada && window.CronometroConfig.orderId) {
            e.preventDefault();
            e.returnValue = ''; 
        }
    });

    const cronometroElement = document.getElementById('cronometro');
    if (!cronometroElement) return;

    // ==========================================
    // 2. MOTOR DEL RELOJ (Híbrido y Seguro)
    // ==========================================
    const orderId = window.CronometroConfig.orderId;
    let startTimeStr = window.CronometroConfig.startedAt;
    const statusPedido = window.CronometroConfig.statusPedido.toLowerCase();
    const surtidoFinalizado = window.CronometroConfig.surtidoFinalizado;

    // LIMPIEZA DE DATOS DE FLASK
    if (startTimeStr === 'None' || startTimeStr === 'null') {
        startTimeStr = ''; 
    }

    // DIAGNÓSTICO EN CONSOLA (Presiona F12 para verlo)
    console.log("⌚ INICIANDO RELOJ...");
    console.log("- Order ID:", orderId);
    console.log("- Hora de Flask:", startTimeStr || "Vacio");

    // SISTEMA HÍBRIDO
    if (!startTimeStr) {
        startTimeStr = localStorage.getItem('reloj_inicio_' + orderId);
        console.log("- Hora de Memoria Local:", startTimeStr || "Vacio");
    } else if (orderId) {
        localStorage.setItem('reloj_inicio_' + orderId, startTimeStr);
    }

    // Doble chequeo por si la memoria devolvió la palabra "null"
    if (startTimeStr === 'null' || startTimeStr === 'None') startTimeStr = '';

    const yaTermino = (statusPedido === "surtido" || statusPedido === "enviado" || surtidoFinalizado);
    const empezo = (startTimeStr && startTimeStr !== '');

    console.log("- ¿Empezó?:", empezo);

    let timeoutInactividad;
    let relojPausado = false;
    let momentoInicioPausa = null;
    const TIEMPO_LIMITE_MS = window.CronometroConfig.tiempoLimiteMinutos * 60 * 1000; 

    let tiempoEfectivo = 0;
    let usaCalculoMemoria = false;
    let startTimeObjeto = null;

    if (empezo) {
        cronometroElement.classList.remove('text-danger');
        cronometroElement.classList.add('text-primary');

        if (window.CronometroConfig.elapsedSeconds > 0) {
            tiempoEfectivo = window.CronometroConfig.elapsedSeconds - window.CronometroConfig.tiempoPerdido;
            if (tiempoEfectivo < 0) tiempoEfectivo = 0;
        } else {
            usaCalculoMemoria = true;
            // Reemplazamos espacio por T para evitar NaN en Android/Safari
            const fechaLimpia = startTimeStr.replace(' ', 'T');
            startTimeObjeto = new Date(fechaLimpia);
        }

        function actualizarReloj() {
            if (yaTermino) {
                cronometroElement.classList.replace('text-primary', 'text-success');
                if(cronometroElement.parentElement && cronometroElement.parentElement.classList.contains('border-primary-subtle')) {
                    cronometroElement.parentElement.classList.replace('border-primary-subtle', 'border-success-subtle');
                }
                return;
            }

            if (!relojPausado) {
                if (usaCalculoMemoria && startTimeObjeto) {
                    let now = new Date();
                    let diffMs = now - startTimeObjeto;
                    if (diffMs < 0) diffMs = 0;
                    tiempoEfectivo = Math.floor(diffMs / 1000) - window.CronometroConfig.tiempoPerdido;
                    if (tiempoEfectivo < 0) tiempoEfectivo = 0;
                } else {
                    tiempoEfectivo++;
                }
            }

            const horas = Math.floor(tiempoEfectivo / 3600);
            const minutos = Math.floor((tiempoEfectivo % 3600) / 60);
            const segundos = tiempoEfectivo % 60;

            cronometroElement.textContent = 
                horas.toString().padStart(2, '0') + ':' + 
                minutos.toString().padStart(2, '0') + ':' + 
                segundos.toString().padStart(2, '0');
        }

        if (!yaTermino) {
            setInterval(actualizarReloj, 1000);
        }
        actualizarReloj();
        
    } else {
        cronometroElement.textContent = "--:--:--";
        cronometroElement.classList.replace('text-primary', 'text-danger');
    }

    // ==========================================
    // 3. SENSOR DE INACTIVIDAD
    // ==========================================
    const modalElement = document.getElementById('modalInactividad');
    if(modalElement && window.bootstrap) {
        const modalInactividad = new bootstrap.Modal(modalElement);

        function reiniciarSensor() {
            if (relojPausado || yaTermino) return;
            clearTimeout(timeoutInactividad);
            
            timeoutInactividad = setTimeout(() => {
                relojPausado = true;
                momentoInicioPausa = Date.now() - TIEMPO_LIMITE_MS;
                modalInactividad.show();
                if(cronometroElement) cronometroElement.classList.replace('text-primary', 'text-warning');
            }, TIEMPO_LIMITE_MS);
        }

        window.addEventListener('mousemove', reiniciarSensor);
        window.addEventListener('keypress', reiniciarSensor);
        window.addEventListener('touchstart', reiniciarSensor);
        window.addEventListener('scroll', reiniciarSensor);
        reiniciarSensor();

        window.reanudarReloj = function() {
            let ahora = Date.now();
            let tiempoMuertoMs = ahora - momentoInicioPausa;
            let segundosADescontar = Math.floor(tiempoMuertoMs / 1000);
            
            let btn = document.querySelector('#modalInactividad .btn-warning');
            if (btn) {
                btn.innerHTML = '<span class="spinner-border spinner-border-sm me-2"></span>Reanudando...';
                btn.disabled = true;
            }

            fetch(window.CronometroConfig.urlAjustarTiempo, {
                method: 'POST',
                headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
                body: `order_id=${orderId}&segundos=${segundosADescontar}`
            })
            .then(response => {
                if (!response.ok) throw new Error("Error de red");
                return response.json();
            })
            .then(data => {
                if (usaCalculoMemoria && startTimeObjeto) {
                    startTimeObjeto = new Date(startTimeObjeto.getTime() + (segundosADescontar * 1000));
                    let yyyy = startTimeObjeto.getFullYear();
                    let mm = (startTimeObjeto.getMonth()+1).toString().padStart(2,'0');
                    let dd = startTimeObjeto.getDate().toString().padStart(2,'0');
                    let hh = startTimeObjeto.getHours().toString().padStart(2,'0');
                    let min = startTimeObjeto.getMinutes().toString().padStart(2,'0');
                    let ss = startTimeObjeto.getSeconds().toString().padStart(2,'0');
                    localStorage.setItem('reloj_inicio_' + orderId, `${yyyy}-${mm}-${dd} ${hh}:${min}:${ss}`);
                }
                window.location.reload(); 
            })
            .catch(error => {
                alert("Hubo un error de conexión.");
                if (btn) {
                    btn.innerHTML = '<i class="bi bi-play-circle-fill me-2"></i>REANUDAR PROCESO';
                    btn.disabled = false;
                }
            });
        };
    }

    // ==========================================
    // 4. DETECCIÓN DE ABANDONO
    // ==========================================
    (function() {
        if (!orderId || yaTermino || !empezo) return;

        const storageKey = 'reloj_latido_orden_' + orderId;
        
        function verificarTiempoMuerto() {
            const lastTick = localStorage.getItem(storageKey);
            const now = Date.now();
            
            if (lastTick && !isNaN(lastTick)) {
                const diffSeconds = Math.floor((now - parseInt(lastTick)) / 1000);
                if (diffSeconds > 180) {
                    localStorage.setItem(storageKey, now.toString());
                    let data = new URLSearchParams();
                    data.append('order_id', orderId);
                    data.append('segundos', diffSeconds); 
                    
                    fetch(window.CronometroConfig.urlAjustarTiempo, {
                        method: 'POST',
                        headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
                        body: data
                    }).then(() => window.location.reload())
                      .catch(err => console.error("Error abandono:", err));
                    
                    return; 
                }
            }
            localStorage.setItem(storageKey, now.toString());
        }

        verificarTiempoMuerto();

        document.addEventListener('visibilitychange', function() {
            if (document.visibilityState === 'visible') verificarTiempoMuerto();
        });
        setInterval(verificarTiempoMuerto, 5000);
    })();
});