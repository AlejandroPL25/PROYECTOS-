const inputFotos = document.getElementById('input-fotos');
    const previewContainer = document.getElementById('preview-container');
    const btnSubmit = document.getElementById('btn-submit');
    const video = document.getElementById('video');

    let archivosActuales = [];

    async function startWebcam() {
        try {
            const stream = await navigator.mediaDevices.getUserMedia({ video: true });
            video.srcObject = stream;
            document.getElementById('camera-container').style.display = 'block';
            document.getElementById('btn-open-webcam').style.display = 'none';
        } catch (err) {
            alert("Acceso denegado a la cámara. Usa localhost o HTTPS.");
            console.error(err);
        }
    }

    function takeSnapshot() {
        const canvas = document.createElement('canvas');
        canvas.width = video.videoWidth;
        canvas.height = video.videoHeight;
        const ctx = canvas.getContext('2d');
        ctx.drawImage(video, 0, 0, canvas.width, canvas.height);
        
        canvas.toBlob((blob) => {
            const file = new File([blob], `final_${Date.now()}.jpg`, { type: "image/jpeg" });
            archivosActuales.push(file);
            renderPreviews();
        }, 'image/jpeg');
    }

    if(inputFotos) {
        inputFotos.addEventListener('change', () => {
            const nuevos = Array.from(inputFotos.files);
            archivosActuales = [...archivosActuales, ...nuevos];
            renderPreviews();
        });
    }

    function renderPreviews() {
        previewContainer.innerHTML = '';
        archivosActuales.forEach((file, index) => {
            const reader = new FileReader();
            reader.onload = (e) => {
                const div = document.createElement('div');
                div.className = 'col-4';
                div.innerHTML = `
                    <div class="preview-item">
                        <img src="${e.target.result}" class="preview-img">
                        <button type="button" class="btn-remove" onclick="eliminarFoto(${index})">
                            <i class="bi bi-x"></i>
                        </button>
                    </div>
                `;
                previewContainer.appendChild(div);
            };
            reader.readAsDataURL(file);
        });
        if(btnSubmit) btnSubmit.disabled = archivosActuales.length === 0;
        actualizarInputFiles();
    }

    // NECESARIO hacer la función global para el botón "x" de las fotos
    window.eliminarFoto = function(index) {
        archivosActuales.splice(index, 1);
        renderPreviews();
    }

    function actualizarInputFiles() {
        const dataTransfer = new DataTransfer();
        archivosActuales.forEach(file => dataTransfer.items.add(file));
        if(inputFotos) inputFotos.files = dataTransfer.files;
    }

window.eliminarFotoServidor = function(fotoId) {
    if(confirm("¿Seguro que deseas eliminar permanentemente esta foto del expediente?")) {
        fetch(`/operador/api/borrar_foto/${fotoId}`, {
            method: 'POST'
        })
        .then(res => res.json())
        .then(data => {
            if(data.success) {
                // Desaparecemos la foto de la pantalla suavemente
                const fotoElement = document.getElementById(`foto-guardada-${fotoId}`);
                fotoElement.style.transition = "opacity 0.3s, transform 0.3s";
                fotoElement.style.opacity = "0";
                fotoElement.style.transform = "scale(0.8)";
                setTimeout(() => fotoElement.remove(), 300);
            } else {
                alert("No se pudo eliminar la foto del servidor.");
            }
        })
        .catch(err => alert("Error de conexión: " + err));
    }
}