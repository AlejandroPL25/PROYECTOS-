document.addEventListener("DOMContentLoaded", () => {
    // 1. ANIMACIÓN DE ENTRADA EN CASCADA (Intersection Observer)
    const elementsToAnimate = document.querySelectorAll('.animate-slide-up');
    
    // Configuramos el observador para detectar cuando el elemento entra en pantalla
    const observerOptions = {
        root: null,
        rootMargin: '0px',
        threshold: 0 
    };

    const observer = new IntersectionObserver((entries, observer) => {
        entries.forEach((entry, index) => {
            if (entry.isIntersecting) {
                // Le damos un pequeño retraso a cada tarjeta para que no salgan todas de golpe
                setTimeout(() => {
                    entry.target.classList.add('visible');
                }, index * 120); // 120ms de retraso por cada elemento en fila
                
                // Dejamos de observar el elemento para que la animación solo ocurra una vez
                observer.unobserve(entry.target);
            }
        });
    }, observerOptions);

    // Comenzamos a observar todos los elementos con la clase
    elementsToAnimate.forEach(el => observer.observe(el));

    // 2. EFECTO PULSO PARA EL CRONÓMETRO (Solo si el pedido está en curso)
    const statusPedido = "{{ pedido.status }}";
    if(statusPedido === "En curso") {
        const cronometro = document.querySelector('.bi-stopwatch-fill');
        if(cronometro) cronometro.classList.add('pulse-active', 'text-warning');
    }
});