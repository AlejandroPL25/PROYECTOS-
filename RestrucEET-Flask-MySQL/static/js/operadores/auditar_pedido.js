document.addEventListener('DOMContentLoaded', function() {
    const totalDisplay = document.getElementById('totalPiezasDisplay');
    const inputsCantidad = document.querySelectorAll('.audit-qty-input');
    const checkConfirmacion = document.getElementById('checkConfirmacion');
    const btnAprobar = document.getElementById('btnAprobar');

    // 1. Habilitar botón de guardado solo si se confirma el checkbox
    if (checkConfirmacion && btnAprobar) {
        checkConfirmacion.addEventListener('change', function() {
            btnAprobar.disabled = !this.checked;
        });
    }

    // 2. Suma en tiempo real
    function recalcularTotal() {
        let acumulado = 0;
        inputsCantidad.forEach(input => {
            acumulado += parseInt(input.value) || 0;
        });
        if (totalDisplay) {
            totalDisplay.textContent = acumulado;
        }
    }

    // 3. Lógica de controles + / -
    document.querySelectorAll('.stepper-control').forEach(stepper => {
        const input = stepper.querySelector('.audit-qty-input');
        const btnMinus = stepper.querySelector('.btn-minus');
        const btnPlus = stepper.querySelector('.btn-plus');
        const maxVal = parseInt(input.getAttribute('data-max')) || 0;

        btnMinus.addEventListener('click', function() {
            let actual = parseInt(input.value) || 0;
            if (actual > 0) {
                input.value = actual - 1;
                recalcularTotal();
            }
        });

        btnPlus.addEventListener('click', function() {
            let actual = parseInt(input.value) || 0;
            if (actual < maxVal) {
                input.value = actual + 1;
                recalcularTotal();
            }
        });

        input.addEventListener('input', function() {
            let actual = parseInt(this.value) || 0;
            if (actual > maxVal) this.value = maxVal;
            if (actual < 0) this.value = 0;
            recalcularTotal();
        });
    });

    // 4. NUEVA LÓGICA: Validar si hubo cambios y mostrar Modal de justificación
    const formAuditoria = document.getElementById('formAuditoria');
    const modalMotivoEl = document.getElementById('modalMotivo');
    // Inicializamos el modal de Bootstrap solo si existe en el HTML
    const modalMotivo = modalMotivoEl ? new bootstrap.Modal(modalMotivoEl) : null;
    const textoMotivo = document.getElementById('textoMotivo');
    const inputMotivoOculto = document.getElementById('motivoModificacion');
    const btnConfirmarMotivo = document.getElementById('btnConfirmarMotivo');

    if(formAuditoria) {
        formAuditoria.addEventListener('submit', function(e) {
            let huboCambios = false;
            
            // Recorremos todos los inputs para ver si alguno bajó de su cantidad original (data-max)
            inputsCantidad.forEach(input => {
                const maxVal = parseInt(input.getAttribute('data-max')) || 0;
                const actual = parseInt(input.value) || 0;
                if(actual < maxVal) {
                    huboCambios = true;
                }
            });

            // Si se detectó que faltan productos y el motivo (input oculto) sigue vacío
            if(huboCambios && inputMotivoOculto.value.trim() === "") {
                e.preventDefault(); // Detenemos el envío automático al backend
                if(modalMotivo) {
                    modalMotivo.show(); // Mostramos la ventana emergente
                }
            }
            // Si no hubo cambios (huboCambios = false), o ya hay motivo, 
            // no entra a este 'if' y el formulario se envía normalmente.
        });
    }

    // Lógica del botón "Confirmar y Guardar" dentro de la ventana emergente
    if(btnConfirmarMotivo) {
        btnConfirmarMotivo.addEventListener('click', function() {
            if(textoMotivo.value.trim() === "") {
                alert("Por favor, ingresa el motivo antes de continuar.");
                textoMotivo.focus();
                return;
            }
            
            // 1. Copiamos el texto que escribió el operador al input oculto del formulario
            inputMotivoOculto.value = textoMotivo.value.trim();
            
            // 2. Cerramos el modal de Bootstrap
            if(modalMotivo) {
                modalMotivo.hide();
            }
            
            // 3. Forzamos el envío del formulario al backend ahora que ya tiene la justificación
            formAuditoria.submit(); 
        });
    }
});