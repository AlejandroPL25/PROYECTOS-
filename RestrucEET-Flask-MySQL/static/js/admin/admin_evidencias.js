// MAGIA UI/UX Y ANIMACIÓN EN CASCADA
document.addEventListener('DOMContentLoaded', function() {
    
    // 1. Disparar animaciones escalonadas de las tarjetas
    const cards = document.querySelectorAll('.animate-ui');
    cards.forEach(card => {
        // Obtenemos el índice que pusimos en el HTML para escalonar
        const order = card.style.getPropertyValue('--anim-order') || 0;
        card.style.animationDelay = `${order * 0.1}s`; // 0.1s entre cada foto
        card.classList.add('animate-in');
    });

    // 2. Buscador Dinámico Rápido (Frontend)
    const buscadorInput = document.getElementById('buscadorOrdenes');
    if (buscadorInput) {
        buscadorInput.addEventListener('keyup', function(e) {
            const termino = e.target.value.toLowerCase().trim();
            const tarjetas = document.querySelectorAll('.evidencia-item');

            tarjetas.forEach(tarjeta => {
                const textoTarjeta = tarjeta.textContent.toLowerCase();
                if (textoTarjeta.includes(termino)) {
                    tarjeta.style.display = '';
                    // Reiniciar animación para que no se vea feo al filtrar
                    tarjeta.classList.remove('animate-in');
                    void tarjeta.offsetWidth; // Reflow mágico
                    tarjeta.style.animationDelay = '0s';
                    tarjeta.classList.add('animate-in');
                } else {
                    tarjeta.style.display = 'none';
                }
            });
        });
    }
    
    // 3. Etiqueta dinámica en el Carrusel (Lightbox)
    const myCarousel = document.getElementById('carouselExampleControls');
    if(myCarousel) {
        myCarousel.addEventListener('slid.bs.carousel', function (event) {
            const activeItem = event.relatedTarget;
            const caption = document.getElementById('carouselCaption');
            const btnDescargar = document.getElementById('btnDescargarFoto');
            
            if(activeItem) {
                // Actualiza el texto
                if(caption) caption.innerHTML = activeItem.getAttribute('data-caption') || '';
                
                // Actualiza el link de descarga a la foto que se está viendo actualmente
                if(btnDescargar) {
                    const activeImg = activeItem.querySelector('img');
                    if(activeImg) btnDescargar.href = activeImg.src;
                }
            }
        });
    }
});

// FUNCIONALIDAD DEL ÁLBUM / LIGHTBOX
function abrirAlbum(orderId, ordenSurtido) {
    const modal = new bootstrap.Modal(document.getElementById('albumModal'));
    
    // Configurar Modal
    document.getElementById('albumOrdenSpan').textContent = ordenSurtido;
    
    const carouselInner = document.getElementById('carouselInner');
    const carousel = document.getElementById('carouselExampleControls');
    const spinner = document.getElementById('albumSpinner');
    const albumVacio = document.getElementById('albumVacio');
    const caption = document.getElementById('carouselCaption');
    
    // Limpiar estado anterior
    carouselInner.innerHTML = '';
    carousel.style.display = 'none';
    albumVacio.style.display = 'none';
    caption.innerHTML = '';
    spinner.style.display = 'block';
    
    modal.show();

    // Petición a la Base de Datos
    fetch(`/admin/api/obtener_rutas_fotos/${orderId}`)
        .then(response => response.json())
        .then(data => {
            spinner.style.display = 'none';
            const btnDescargar = document.getElementById('btnDescargarFoto');
            
            if (data.fotos && data.fotos.length > 0) {
                let htmlContent = '';
                
                data.fotos.forEach((foto, index) => {
                    const activeClass = index === 0 ? 'active' : '';
                    
                    let etiqueta = '';
                    if (foto.tipo === 'ANTES_PESO') {
                        etiqueta = '<i class="bi bi-box-seam me-2 text-info"></i>Contenido a empacar';
                    } else if (foto.tipo === 'DESPUES_PESO') {
                        etiqueta = '<i class="bi bi-send-check-fill me-2 text-success"></i>Bulto finalizado';
                    } else {
                        etiqueta = foto.tipo;
                    }
                    
                    htmlContent += `
                        <div class="carousel-item ${activeClass} text-center h-100" data-caption='${etiqueta}'>
                            <img src="/admin/api/ver_foto/${foto.id}" class="p-2" alt="Evidencia">
                        </div>
                    `;
                });
                
                carouselInner.innerHTML = htmlContent;
                
                // Efecto FadeIn para el carrusel
                carousel.style.opacity = '0';
                carousel.style.display = 'block';
                setTimeout(() => { carousel.style.transition = 'opacity 0.4s'; carousel.style.opacity = '1'; }, 50);
                
                // Etiqueta de la primera foto
                caption.innerHTML = data.fotos[0].tipo === 'ANTES_PESO' ? 
                    '<i class="bi bi-box-seam me-2 text-info"></i>Contenido a empacar' : 
                    '<i class="bi bi-send-check-fill me-2 text-success"></i>Bulto finalizado';

                // Configurar el botón de descarga para la PRIMERA foto
                if(btnDescargar) {
                    btnDescargar.href = `/admin/api/ver_foto/${data.fotos[0].id}`;
                    btnDescargar.download = `Evidencia_Ord_${ordenSurtido}_${data.fotos[0].tipo}.jpg`;
                    btnDescargar.style.display = 'inline-flex';
                }

            } else {
                albumVacio.style.display = 'block';
                if(btnDescargar) btnDescargar.style.display = 'none';
            }
        })
        .catch(error => {
            console.error('Error cargando fotos:', error);
            spinner.style.display = 'none';
            albumVacio.style.display = 'block';
            const btnDescargar = document.getElementById('btnDescargarFoto');
            if(btnDescargar) btnDescargar.style.display = 'none';
        });
}