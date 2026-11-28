# Manual del administrador

Los administradores ven los pedidos de su sucursal. La sucursal **TODAS** (administrador general) ve todo;
**CDMX** ve solo "Almacenes México"; las demás sucursales ven el resto.

## Centro de Control (/admin/)
- Buscador rápido por pedido, cliente o referencia.
- Accesos: Consulta de Pedidos, Evidencias Fotográficas, Reportes y Métricas, Gestión de Incidencias y
  Autorización de Solicitudes (marca "Requiere atención" cuando hay pendientes).

## Consulta de Pedidos (/admin/pedidos)
- Lista paginada de pedidos con búsqueda. **Ver detalle** abre el expediente:
  empacador, auditor, cliente, destino, cronómetro (inicio, fin, tiempo pausado y duración neta),
  contenido por caja o pallet, historial de incidencias y ajustes de auditoría.
- **Ver Ajustes de Auditoría** muestra qué productos se modificaron, cantidad original vs. enviada y el motivo.
- Desde el detalle se pueden agregar, eliminar o mover series entre cajas, y generar el PDF del comprobante.

## Autorización de Solicitudes (/admin/solicitudes_resurtido)
Bandeja con lo que piden los operadores:
- **Cambios de estatus** (mover a Pendiente, En curso, Surtido, Enviado, Entregado o Cancelado).
- **Reapertura de Caja**: el operador necesita meter piezas en una unidad ya cerrada.
- **Resurtido**: el pedido quedó con faltantes.
Para cada una: **Aprobar Solicitud** o **Rechazar Solicitud** (el rechazo pide un motivo).
En **Autorizar Resurtido** se elige el camino:
- **Habilitar Resurtido**: el operador puede seguir escaneando y agregando piezas.
- **Habilitar Cierre Parcial**: el operador finaliza el pedido como está y pasa al pesaje.
El comentario es obligatorio para la trazabilidad.

## Gestión de Incidencias (/admin/incidencias)
- Monitor de incidencias por orden, con tipo, áreas involucradas y fecha. **Revisar** abre el detalle por orden
  (incidencias generales y por producto).
- Un pedido con incidencia queda bloqueado hasta que se autoriza su gestión en la bandeja de solicitudes.

## Evidencias Fotográficas (/admin/evidencias_empaque)
- Galería por pedido con las fotos ANTES y DESPUÉS del pesaje. Sirve para aclaraciones con clientes.

## Reportes y Métricas (/admin/reportes/estadisticas)
- Filtra por rango de fechas y operador. Métricas: Volumen, Eficiencia (horas promedio), Desglose de cajas/pallets e
  Incidencias (por empacador, tipo o área). Al dar clic en una barra se ve el detalle.

## Entregas de choferes (/admin/ver_entregas_choferes)
- Lista de pedidos entregados con quién recibió. Desde el detalle se ven la factura firmada, las fotos de entrega y el PDF.

## Logística y Envíos (/admin/logistica) — rol Logística
- **Pedidos Listos para Envío**, ordenados por código postal y fecha. Puedes seleccionar varios y **Asignar Seleccionados**.
- Al asignar, el sistema da una **Recomendación del Sistema** y eliges:
  - **ALMEX** o **Estafeta** (paqueterías con rastreo integrado).
  - **Ruta Local (Chofer Interno)**: eliges chofer titular, unidad y personal de apoyo; puedes añadir otro camión.
  - **Otra Paquetería / Guía Manual**: escribes paquetería y número de guía.
- **Envíos Locales** y **Envíos Paqueterías** muestran lo despachado, su estado y evidencias. Con
  **Corregir Asignación de Envío** se cambia la opción elegida.
- En paqueterías, **Asignar Guías a Cajas** vincula cada guía con su caja o pallet.
- El rastreo de paqueterías se actualiza solo; cuando la paquetería reporta entrega, el pedido pasa a Entregado.

## E-commerce (/admin/ecommerce) — rol E-commerce
- Pedidos de tiendas en línea agrupados por canal (Mercado Libre, Distribuidor, Marca A, Marca B, Otros), con búsqueda
  y detalle con evidencias.

## Portal de vendedores (/vendedores/)
- Buscador público de órdenes para el equipo de ventas: línea de tiempo del pedido, cajas, paquetería, incidencias,
  evidencias y exportación a PDF o Excel.
