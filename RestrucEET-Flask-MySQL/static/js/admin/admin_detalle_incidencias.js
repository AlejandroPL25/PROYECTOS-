// MAGIA UI/UX: ANIMACIÓN EN CASCADA AL CARGAR
document.addEventListener("DOMContentLoaded", () => {
    
    // Seleccionamos los bloques que queremos animar (Tarjeta Resumen y Tickets de Incidencias)
    const uiElements = document.querySelectorAll('.animate-ui');
    
    uiElements.forEach(el => {
        // Leemos el índice que inyectamos desde Jinja (--anim-order)
        const order = el.style.getPropertyValue('--anim-order') || 0;
        
        // Multiplicamos por 0.15 segundos para generar un retraso orgánico y secuencial
        el.style.animationDelay = `${order * 0.15}s`; 
        
        // Disparamos la animación CSS
        el.classList.add('animate-in');
    });

});