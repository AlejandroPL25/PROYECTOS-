// --- SISTEMA INTELIGENTE DE PAUSA POR ABANDONO ---
// Detecta si el operador cerró la pestaña, apagó la pantalla o la PC hibernó
(function() {
    // Tomamos el ID de la orden que Flask inyecta en el HTML
    const orderId = '{{ order_id }}'; 
    if (!orderId) return;

    // Creamos una llave única para esta orden en la memoria del navegador
    const storageKey = 'reloj_latido_orden_' + orderId;
    
    function verificarTiempoMuerto() {
        const lastTick = localStorage.getItem(storageKey);
        const now = Date.now();
        
        if (lastTick && !isNaN(lastTick)) {
            // Calculamos los segundos que la página estuvo "cerrada" o "muerta"
            const diffSeconds = Math.floor((now - parseInt(lastTick)) / 1000);
            
            // Si pasaron más de 3 minutos (180 segundos), lo cobramos como pausa
            if (diffSeconds > 180) {
                console.log(`Abandono detectado. Descontando ${diffSeconds} segundos...`);
                
                // 1. ¡CLAVE! Actualizamos el latido ANTES de recargar para no hacer un bucle infinito
                localStorage.setItem(storageKey, now.toString());
                
                // 2. Preparamos los datos para tu servidor
                let data = new FormData();
                data.append('order_id', orderId);
                data.append('segundos', diffSeconds); 
                
                // 3. Enviamos el tiempo muerto a tu ruta existente
                fetch("{{ url_for('operador_pedidos.ajustar_tiempo_reloj') }}", {
                    method: 'POST',
                    body: data
                }).then(() => {
                    // 4. Recargamos la página para que el reloj visual muestre la hora real
                    window.location.reload();
                }).catch(err => console.error("Error al reportar abandono:", err));
                
                return; // Detenemos la ejecución mientras la página recarga
            }
        }
        
        // Guardamos el latido actual
        localStorage.setItem(storageKey, now.toString());
    }

    // 1. Revisar al cargar la página (cubre el caso de cerrar la pestaña el día anterior)
    verificarTiempoMuerto();

    // 2. Revisar si el usuario minimizó el navegador y acaba de regresar
    document.addEventListener('visibilitychange', function() {
        if (document.visibilityState === 'visible') {
            verificarTiempoMuerto();
        }
    });

    // 3. Guardar el latido continuamente (cubre el caso de que la PC se suspenda/hiberne)
    setInterval(() => {
        verificarTiempoMuerto();
    }, 5000);
})();