# Manual del operador de almacén

## Pantalla principal: Pedidos Disponibles (/operador/pedidos)
- Muestra los pedidos de tu área (General, E-commerce o Ambas) y de tu sucursal.
- Hay un buscador arriba: puedes buscar por número de pedido, cliente o SKU.
- Cada pedido muestra un botón según su estatus:
  - **Pendiente y sin auditar** → botón **Auditar** (el botón Surtir aparece bloqueado con candado). Primero se audita.
  - **Pendiente y ya auditado** → botón **Surtir**.
  - **En curso** → botón **Retomar**: te regresa exactamente al paso donde te quedaste.
  - **Surtido o Entregado** → menú **Documentos**: Reporte PDF, Etiquetas Internas y Etiquetas Externas para reimprimir.
- Si un pedido no aparece: puede ser de otra área o sucursal, o estar en un estatus que ya no se trabaja (Cancelado). Pide a un administrador que lo revise.

## Paso 1 — Auditoría del pedido (botón Auditar)
1. En **Responsable de Auditoría** elige quién audita ("Yo mismo" o alguien del personal registrado).
2. Revisa cada producto contra lo físico. Usa **Restar** solo si faltan piezas o vienen dañadas. Nunca se puede aumentar por encima de lo esperado.
3. Marca la casilla "Confirmo que el conteo físico coincide…" y presiona **Guardar y Finalizar Auditoría**.
4. Si bajaste cantidades, el sistema pide una **Justificación de Faltantes** (ej. producto dañado, no había en rack). Es obligatoria.
5. Si hubo faltantes, el sistema avisa por correo al vendedor del cliente.
Después de auditar, el pedido muestra "Auditado" y se habilita **Surtir**.

## Paso 2 — Configurar cajas (solo pedidos generales)
- Al presionar **Surtir** por primera vez, el sistema muestra el **Asistente de Cubicaje** con un plan sugerido de cajas y pallets (Empaque Dinámico, Cubicaje de Pallet Directo o Mixto).
- El plan es solo una sugerencia. La opción recomendada es **Empaque Dinámico / Modo Libre**: escaneas libremente y eliges la caja real durante el proceso.
- Presiona **Confirmar e Iniciar Surtido**.
- Los pedidos **E-commerce / express** se saltan este paso: el sistema crea el plan en modo libre automáticamente.

## Paso 3 — Surtido: escanear productos y series (pantalla Control de Surtido)
1. Selecciona el contenedor real (caja, bolsa o pallet) en "Selecciona si usarás una caja, bolsa o pallet físico".
2. Elige el **modo de registro**:
   - **Lote a Granel (Escaneo Rápido)** — recomendado: escaneas varias series seguidas con la pistola, cada escaneo baja un renglón.
   - **Individual (1 por 1)**.
   - **Rango Consecutivo (Teórico)**: genera series consecutivas a partir de una inicial y una cantidad.
3. Escanea el **UPC** del producto y después sus **códigos de serie**.
4. Presiona **Registrar Producto** para guardar. Puedes registrar en partes para guardar tu progreso.
- La **Báscula Virtual** muestra el peso acumulado contra el límite del contenedor y avisa cuando estás cerca del límite.
- La caja se **cierra sola** cuando registras todo lo que le toca. También puedes cerrarla a mano con **Cerrar unidad y abrir otra** si ya está físicamente llena.
- Dentro de un pallet puedes usar **Crear Sub-Caja / Iniciar Caja Interna** para agrupar productos pequeños.
- **Foto Rápida** te deja subir fotos al expediente en cualquier momento.
- La tabla **Últimos Registros** muestra lo escaneado; desde ahí puedes buscar una serie.

### Errores comunes al escanear
- "El UPC … no pertenece a los productos asignados a este pedido": escaneaste un producto que no está en el pedido o en la caja actual. Verifica el producto físico.
- "Las siguientes series ya estaban registradas": la serie ya existe en el sistema (duplicada). No la registres; repórtala como incidencia "Código de serie duplicado".
- Código ilegible o QR que el programa no acepta: repórtalo con **Reportar Problema**.

### Si necesitas meter algo en una caja que ya se cerró
1. Presiona **Solicitar Permiso para Unidad Cerrada**. Se envía una solicitud al administrador y verás "Esperando Permiso de Reapertura…".
2. Cuando el administrador aprueba, aparece **Añadir a Unidad Cerrada (Aprobado)**: abre el Escáner de Emergencia, elige la unidad, escanea UPC y series, y presiona **Registrar y Volver a Cerrar**.

## Paso 4 — Fotos ANTES (Captura de Evidencias)
- Al terminar de escanear todo, el sistema te lleva a tomar fotos de los productos dentro de la caja abierta.
- Puedes usar la cámara de la laptop o el **Modo Android** (cámara o galería del dispositivo).
- Presiona **Guardar Evidencias** y luego **Ir al Pesaje**.

## Paso 5 — Validación de peso (Estación de Báscula)
- Captura el **Peso Real (kg)** de cada caja o pallet. El sistema lo compara contra el **Peso Teórico**.
- Presiona **Validar Todos los Pesos**. Si un peso no coincide, revisa el contenido de esa caja y vuelve a pesar.
- Cuando todo está validado aparece "Pesaje Completado". Ahí puedes **Imprimir Etiquetas Externas**.

## Paso 6 — Fotos DESPUÉS y finalizar
- Toma fotos de la caja **sellada (emplayada y flejada) y pesada**.
- Presiona **Guardar Fotos Finales** y después **Finalizar Pedido Totalmente**. El pedido pasa a Surtido.

## Cierre Express (pedidos E-commerce)
En lugar de los pasos 4 a 6 hay una sola pantalla:
1. Foto del producto empacado (ANTES).
2. **Peso exacto en báscula (kg)**: debe coincidir con el peso esperado, si no, el sistema marca error.
3. Foto de la caja o bolsa CERRADA.
4. **Finalizar y Guardar**. Si te falta algo, usa **Guardar Fotos Parciales** y continúa después.

## Incidencias (Reportar Problema / Revisar Faltantes)
- Tipos: código ilegible, serie duplicada, QR no aceptado, producto dañado, sin código de serie, faltante, producto incorrecto, error de inventario, cancelación del cliente u otro.
- Elige el área donde se originó (Diseño, Pickeadores, Devoluciones) y describe el problema con detalle.
- Al registrarla se notifica al administrador y **el pedido queda bloqueado** en el estado solicitado hasta que lo autorice.
- Si el surtido terminó con faltantes, aparece el botón **Revisar Faltantes** para reportarlos.

## Reloj del pedido
- El cronómetro mide el tiempo de surtido. Si detecta inactividad, se **pausa automáticamente** ("Sistema Pausado") para no afectar tus métricas.
- Presiona **REANUDAR** para continuar. El tiempo en pausa no cuenta.

## Etiquetas e impresión
- Etiquetas internas (packing slip) y externas (Zebra) se imprimen desde la pantalla de surtido, la báscula o el menú Documentos.
- Si la impresora no responde, verifica con el administrador que tu usuario tenga configurada la IP de tu impresora y etiquetadora.

## Podio e historial
- **Podio** (menú superior) muestra el ranking de operadores por puntaje del periodo.
- **Historial** muestra tus periodos anteriores. El puntaje se suma al finalizar cada pedido según los productos empacados.
