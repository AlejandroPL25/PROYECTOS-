document.addEventListener('DOMContentLoaded', function() {
    // 1. Capturamos el input de búsqueda y la tabla
    /*const searchInput = document.querySelector('input[name="q"]');
    const tableBody = document.querySelector('table tbody');
    const rows = tableBody.querySelectorAll('tr');

    // 2. Escuchamos cuando el usuario escribe
    searchInput.addEventListener('keyup', function(e) {
        const term = e.target.value.toLowerCase();

        rows.forEach(row => {
            // Obtenemos todo el texto de la fila (cliente, id, etc.)
            const text = row.textContent.toLowerCase();
            
            // Si el término está en el texto, mostramos la fila, si no, la ocultamos
            if (text.includes(term)) {
                row.style.display = '';
            } else {
                row.style.display = 'none';
            }
        });
        
        // Evitamos que el formulario se envíe si presionan Enter
        if(e.keyCode === 13) e.preventDefault();
    });

    // 3. Evitar que el botón "Buscar" recargue la página
    const searchForm = document.querySelector('form[role="search"]');
    if(searchForm) {
        searchForm.addEventListener('submit', function(e) {
            e.preventDefault();
        });
    }
    */

    // 4. Validación estricta para el botón de borrar pedido
    const deleteButtons = document.querySelectorAll('.btn-delete-order');

    deleteButtons.forEach(button => {
        button.addEventListener('click', function(e) {
            // Detiene la redirección inmediata a Flask
            e.preventDefault(); 
            
            // Guardamos la ruta a la que iba a ir (ej. /admin/borrarPedido/15)
            const deleteUrl = this.getAttribute('href');
            
            // Mostramos la ventana de diálogo
            const userInput = prompt('⚠️ ATENCIÓN: Esta eliminará el pedido.\n\nPara confirmar, escriba la palabra ELIMINAR:');

            // Validación estricta (distingue mayúsculas de minúsculas)
            if (userInput === 'ELIMINAR') {
                // Si escribió correctamente, mandamos a llamar a tu ruta de Flask
                window.location.href = deleteUrl; 
            } else if (userInput !== null) {
                // Si escribió algo diferente (ej. "eliminar", "Eliminar" o se equivocó)
                alert('Palabra incorrecta. Se canceló la eliminación del pedido.');
            }
            // Si userInput es null (le dio clic en Cancelar), simplemente no hace nada
        });
    });
});