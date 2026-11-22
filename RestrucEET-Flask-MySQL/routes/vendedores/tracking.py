import os
import io
import re
from openpyxl import Workbook
from openpyxl.styles import Alignment, Border, Font, PatternFill, Side
from flask import Blueprint, request, jsonify, send_from_directory, send_file, abort, current_app
from db.db import conectar_db, sp_uno, sp_todos

tracking_bp = Blueprint('tracking_orden', __name__, url_prefix='/api/tracking')
UPLOAD_ROOT = os.getenv('UPLOAD_ROOT', '/ruta/absoluta/a/uploads')

def get_upload_root():
    return os.path.join(current_app.root_path, 'uploads')

def _iso(fecha):
    return fecha.isoformat() if fecha else None


def _obtener_contenido(cursor, order_id):
    """SKUs de la orden con sus números de serie escaneados."""
    items = sp_todos(cursor, 'sp_tracking_contenido_pedido', [order_id])

    series_por_upc = {}
    for r in sp_todos(cursor, 'sp_listar_series_pedido', [order_id]):
        series_por_upc.setdefault(r['upc'], []).append(r['series_code'])

    return [{
        'sku':         it['product_sku'],
        'upc':         it['upc'],
        'descripcion': it['description'],
        'cantidad':    int(it['cantidad']),
        'series':      series_por_upc.get(it['upc'], [])
    } for it in items]


def _obtener_incidencias(cursor, order_id):
    """Incidencias de orden y de envío, unificadas."""
    incidencias = []

    for r in sp_todos(cursor, 'sp_tracking_incidencias_orden', [order_id]):
        incidencias.append({
            'id':               r['id'],
            'origen':           'orden',
            'tipo':             r['tipo'],
            'area_responsable': r['area_responsable'],
            'descripcion':      r['descripcion'],
            'fecha':            _iso(r['created_at'])
        })

    # order_id es PK en esta tabla: a lo mucho una fila por orden
    for r in sp_todos(cursor, 'sp_obtener_incidencia_envio', [order_id]):
        incidencias.append({
            'id':          r['order_id'],
            'origen':      'envio',
            'tipo':        'Incidencia de envío',
            'descripcion': r['descripcion'],
            'fecha':       _iso(r['created_at'])
        })

    return incidencias


def _obtener_envio(cursor, orden_surtido):
    try:
        r = sp_uno(cursor, 'sp_tracking_envio_orden', [orden_surtido])
    except Exception as e:
        print(f"Error en _obtener_envio: {e}")
        return None

    if not r:
        return None

    guias = [g['guia'] for g in sp_todos(cursor, 'sp_listar_guias_orden', [orden_surtido]) if g['guia']]

    return {
        'paqueteria':        r.get('paqueteria'),
        'guia':              r.get('guia'),
        'guias':             guias,
        'unidad_transporte': r.get('unidad_transporte'),
        'chofer':            r.get('chofer')
    }

def _horas_entre(inicio, fin, pausados_segundos=0):
    """Devuelve dict con horas decimales y texto legible, o None si falta algún dato."""
    if not inicio or not fin:
        return None
    segundos = (fin - inicio).total_seconds() - (pausados_segundos or 0)
    if segundos < 0:
        segundos = 0
    horas_totales = segundos / 3600
    h = int(horas_totales)
    m = int(round((horas_totales - h) * 60))
    return {
        'horas':   round(horas_totales, 2),
        'texto':   f'{h}h {m}m' if h > 0 else f'{m}m'
    }

def _formatear_segundos(segundos):
    """Convierte segundos puros a texto legible (sin restas), para mostrar tiempo muerto."""
    if not segundos:
        return None
    h = int(segundos // 3600)
    m = int((segundos % 3600) // 60)
    return f'{h}h {m}m' if h > 0 else f'{m}m'



def _obtener_tiempos(row):
    """Cada nodo muestra su hora y la resta contra el nodo anterior."""
    fecha_pedido = row['fecha_pedido']
    creado       = row['created_at']
    surtido      = row['surtido_at']
    iniciado     = row['started_at']
    terminado    = row['finished_at']
    enviado      = row['enviado_at']
    entregado    = row['fecha_entrega']
    pausa_seg    = row['tiempo_pausado_segundos'] or 0

    tiempos = {}

    # surtido_at solo se sella cuando el worker bajó el pedido en 'Surtiendo' y
    # después lo promovió. Distingue los dos escenarios:
    #
    #   surtido_at presente -> created_at es el momento en que ARRANCÓ el
    #       surtido, así que alimenta el nodo 1 y surtido_at el nodo 2.
    #   surtido_at NULL     -> pedidos anteriores a este cambio (y los que
    #       bajaron ya surtidos): created_at sigue siendo el nodo 2 y no hay
    #       nodo 1, exactamente como se venía mostrando.
    if surtido:
        d = _horas_entre(fecha_pedido, creado)
        if d:
            tiempos['surtiendo'] = {'time': creado.strftime('%d/%m/%Y %H:%M'), 'duration': d['texto'], 'horas': d['horas']}

        d = _horas_entre(creado, surtido)
        if d:
            tiempos['surtido'] = {'time': surtido.strftime('%d/%m/%Y %H:%M'), 'duration': d['texto'], 'horas': d['horas']}
    else:
        d = _horas_entre(fecha_pedido, creado)
        if d:
            # Se agrega %d/%m/%Y para mostrar Día/Mes/Año junto a la hora
            tiempos['surtido'] = {'time': creado.strftime('%d/%m/%Y %H:%M'), 'duration': d['texto'], 'horas': d['horas']}

    # El nodo siguiente cuelga del momento real en que el pedido quedó surtido.
    d = _horas_entre(surtido or creado, iniciado)
    if d:
        tiempos['empacando'] = {'time': iniciado.strftime('%d/%m/%Y %H:%M'), 'duration': d['texto'], 'horas': d['horas']}

    # Empacado: started_at -> finished_at (menos pausas), + detalle de tiempo muerto
    d = _horas_entre(iniciado, terminado, pausa_seg)
    if d:
        tiempos['empacado'] = {
            'time':          terminado.strftime('%d/%m/%Y %H:%M'),
            'duration':      d['texto'],
            'horas':         d['horas'],
            'tiempo_muerto': _formatear_segundos(pausa_seg) if pausa_seg > 0 else None
        }

    # "En camino": mostramos la hora siempre que exista enviado_at, aunque no
    # haya finished_at para calcular la duración de la etapa anterior.
    if enviado:
        tiempos['enviado'] = {'time': enviado.strftime('%d/%m/%Y %H:%M')}
        d = _horas_entre(terminado, enviado)
        if d:
            tiempos['enviado']['duration'] = d['texto']
            tiempos['enviado']['horas'] = d['horas']

    # "Entregado": mismo criterio, la hora no depende de que exista enviado_at.
    if entregado:
        tiempos['entregado'] = {'time': entregado.strftime('%d/%m/%Y %H:%M')}
        if row.get('recibido_por'):
            tiempos['entregado']['recibido_por'] = row['recibido_por']
        d = _horas_entre(enviado, entregado)
        if d:
            tiempos['entregado']['duration'] = d['texto']
            tiempos['entregado']['horas'] = d['horas']

    return tiempos
 
@tracking_bp.route('/orden', methods=['GET'])
def buscar_orden():
    q              = (request.args.get('q') or '').strip()
    orden_surtido  = (request.args.get('orden_surtido') or '').strip() 
    grupo_almacen  = (request.args.get('grupo_almacen') or '').strip()
    status_filter  = (request.args.get('status') or '').strip()
    fecha_inicio   = (request.args.get('fecha_inicio') or '').strip()
    fecha_fin      = (request.args.get('fecha_fin') or '').strip()
    
    # Parámetros de paginación
    page           = int(request.args.get('page', 1))
    per_page       = 10
    offset         = (page - 1) * per_page

    if not any([q, orden_surtido, grupo_almacen, status_filter, fecha_inicio, fecha_fin]):
        return jsonify({'error': 'Proporciona al menos un criterio de búsqueda'}), 400

    # --- 1. Buscar en DB local ---
    conn   = None
    cursor = None
    try:
        conn   = conectar_db()
        cursor = conn.cursor(dictionary=True)
        # Los filtros se mandan como parámetros al SP; el que llega vacío (None) no filtra.
        #  - q: búsqueda global (cliente, referencia, factura, no. cliente o guía);
        #       si además es numérico también se compara contra la orden de surtido.
        #  - orden_surtido: solo aplica cuando no hay búsqueda global (igual que antes).
        q_orden   = int(q) if q and q.isdigit() else None
        orden_num = int(orden_surtido) if (not q and orden_surtido.isdigit()) else None
        filtros = [
            q or None,
            q_orden,
            orden_num,
            grupo_almacen or None,
            status_filter or None,
            f"{fecha_inicio} 00:00:00" if fecha_inicio else '2026-07-29 00:00:00',
            f"{fecha_fin} 23:59:59" if fecha_fin else None,
        ]

        # Obtener total de registros y páginas
        total_records = sp_uno(cursor, 'sp_tracking_contar_ordenes', filtros)['total']
        total_pages = max(1, (total_records + per_page - 1) // per_page)

        rows = sp_todos(cursor, 'sp_tracking_buscar_ordenes', filtros + [per_page, offset])

        if total_records > 1:
            return jsonify({
                'fuente':   'local',
                'multiple': True,
                'ordenes': [{
                    'orden_surtido': r['orden_surtido'],
                    'referencia':    r['referencia'],
                    'factura':       r['factura'],
                    'cliente':       r['cliente'],
                    'status':        r['status'],
                    'fecha_pedido':  _iso(r['fecha_pedido'])
                } for r in rows],
                'pagination': {
                    'page': page,
                    'total_pages': total_pages,
                    'total_records': total_records
                }
            }), 200

        if rows:
            row = rows[0]
            order_id = row['id']
            return jsonify({
                'fuente':        'local',
                'status':        row['status'],
                'cliente':       row['cliente'],
                'referencia':    row['referencia'],
                'factura':       row['factura'],
                'orden_surtido': row['orden_surtido'],
                'fecha_pedido':  _iso(row['fecha_pedido']),
                'empacador':     row['empacador'],
                'grupo_almacen': row['grupo_almacen'],
                'factura_firmada': _obtener_factura_firmada(cursor, order_id),
                'evidencias':    _obtener_evidencias(cursor, order_id),
                'contenido':     _obtener_contenido(cursor, order_id),
                'cajas':         _obtener_cajas(cursor, order_id),
                'incidencias':   _obtener_incidencias(cursor, order_id),
                'envio':         _obtener_envio(cursor, row['orden_surtido']),
                'tiempos':       _obtener_tiempos(row)
            }), 200

    except Exception as e:
        return jsonify({'error': f'Error DB local: {str(e)}'}), 500
    finally:
        if cursor:
            try: cursor.close()
            except: pass
        if conn:
            try: conn.close()
            except: pass

    return jsonify({'error': 'Orden no encontrada con los filtros especificados'}), 404

"""
Reporte Excel de la orden de surtido.

Se genera en el servidor con openpyxl porque la build community de SheetJS
(la que carga el front) no escribe estilos de celda.
"""

_XLSX_TITULO      = Font(name='Calibri', size=24)
_XLSX_HEAD_FONT   = Font(name='Calibri', size=12, bold=True)
_XLSX_BANDA_FONT  = Font(name='Calibri', size=12, bold=True, color='FFFFFF')
_XLSX_HEAD_FILL   = PatternFill('solid', fgColor='DDEBF7')
_XLSX_BANDA_FILL  = PatternFill('solid', fgColor='808080')
_XLSX_BORDE       = Border(*[Side(style='thin', color='BFBFBF')] * 4)
_XLSX_ANCHOS      = {'A': 2.5, 'B': 15, 'C': 45, 'D': 11.5, 'E': 14, 'F': 22}


def _xlsx_escribir(ws, fila, col, valor, font=None, fill=None, borde=True, align='left'):
    celda = ws.cell(row=fila, column=col, value=valor)
    if font:
        celda.font = font
    if fill:
        celda.fill = fill
    if borde:
        celda.border = _XLSX_BORDE
    celda.alignment = Alignment(horizontal=align, vertical='top', wrap_text=(col == 3))
    return celda


def _xlsx_nombre_archivo(order_id):
    limpio = re.sub(r'[^A-Za-z0-9_-]', '', str(order_id or 'orden'))
    return f'orden-surtido-{limpio or "orden"}.xlsx'


def _xlsx_banda(ws, fila, texto):
    """Banda gris de ancho completo (B:F) que abre cada sección."""
    ws.merge_cells(start_row=fila, start_column=2, end_row=fila, end_column=6)
    for col in range(2, 7):
        _xlsx_escribir(ws, fila, col, texto if col == 2 else None,
                       font=_XLSX_BANDA_FONT, fill=_XLSX_BANDA_FILL)
    return fila + 1


def _xlsx_encabezados(ws, fila, titulos):
    for i, titulo in enumerate(titulos):
        _xlsx_escribir(ws, fila, 2 + i, titulo, font=_XLSX_HEAD_FONT, fill=_XLSX_HEAD_FILL)
    return fila + 1


@tracking_bp.route('/excel', methods=['POST'])
def exportar_excel():
    data = request.get_json(silent=True) or {}
    items = data.get('items') or []

    wb = Workbook()
    ws = wb.active
    ws.title = 'Orden'
    ws.sheet_view.showGridLines = False

    for letra, ancho in _XLSX_ANCHOS.items():
        ws.column_dimensions[letra].width = ancho

    # --- Título ---
    _xlsx_escribir(ws, 3, 2, 'Resumen de orden de surtido', font=_XLSX_TITULO, borde=False)

    # --- Datos de la orden ---
    encabezados = ['Orden', 'Cliente', 'Fecha', 'Referencia']
    valores     = [
        str(data.get('id') or '—'),
        data.get('client')    or '—',
        data.get('date')      or '—',
        data.get('reference') or '—',
    ]
    for i, (titulo, valor) in enumerate(zip(encabezados, valores)):
        _xlsx_escribir(ws, 5, 2 + i, titulo, font=_XLSX_HEAD_FONT, fill=_XLSX_HEAD_FILL)
        _xlsx_escribir(ws, 6, 2 + i, valor)

    # --- Paquetería ---
    fila = _xlsx_banda(ws, 8, 'Paquetería')
    fila = _xlsx_encabezados(ws, fila, ['Carrier', 'Número de guía', 'Guías de paquetería'])

    guias = [g for g in (data.get('guias') or []) if g not in (None, '')]
    _xlsx_escribir(ws, fila, 2, data.get('carrier')        or '—')
    _xlsx_escribir(ws, fila, 3, data.get('trackingNumber') or '—')
    _xlsx_escribir(ws, fila, 4, ', '.join(str(g) for g in guias) if guias else '—')
    _xlsx_escribir(ws, fila, 5, None)
    _xlsx_escribir(ws, fila, 6, None)
    fila += 1

    # --- Detalle de productos ---
    fila = _xlsx_banda(ws, fila + 1, 'Detalle de productos')
    fila = _xlsx_encabezados(ws, fila, ['SKU', 'Nombre', 'Cantidad', 'Total de serie', 'Números de serie'])

    if not items:
        ws.merge_cells(start_row=fila, start_column=2, end_row=fila, end_column=6)
        _xlsx_escribir(ws, fila, 2, 'Sin productos registrados')
        for col in range(3, 7):
            _xlsx_escribir(ws, fila, col, None)
    else:
        for item in items:
            series = [s for s in (item.get('serials') or []) if s not in (None, '')]
            alto   = max(len(series), 1)
            fin    = fila + alto - 1

            base = [
                item.get('sku')  or 'Sin SKU',
                item.get('name') or 'Sin descripción',
                item.get('qty') if item.get('qty') is not None else 'Sin cantidad',
                len(series),
            ]
            for i, valor in enumerate(base):
                col = 2 + i
                if alto > 1:
                    ws.merge_cells(start_row=fila, start_column=col, end_row=fin, end_column=col)
                _xlsx_escribir(ws, fila, col, valor)
                # Bordes en el resto del rango combinado
                for r in range(fila + 1, fin + 1):
                    ws.cell(row=r, column=col).border = _XLSX_BORDE

            if series:
                for offset, serie in enumerate(series):
                    _xlsx_escribir(ws, fila + offset, 6, str(serie))
            else:
                _xlsx_escribir(ws, fila, 6, 'Sin números de serie')

            fila = fin + 1

    buffer = io.BytesIO()
    wb.save(buffer)
    buffer.seek(0)
    return send_file(
        buffer,
        as_attachment=True,
        download_name=_xlsx_nombre_archivo(data.get('id')),
        mimetype='application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
    )


@tracking_bp.route('/incidencia', methods=['GET'])
def detalle_incidencia():
    origen        = (request.args.get('origen') or '').strip().lower()
    incidencia_id = (request.args.get('id') or '').strip()

    if origen not in ('orden', 'envio') or not incidencia_id:
        return jsonify({'error': 'Parámetros inválidos: se requiere origen (orden|envio) e id'}), 400

    conn, cursor = None, None
    try:
        conn   = conectar_db()
        cursor = conn.cursor(dictionary=True)

        if not incidencia_id.isdigit():
            return jsonify({'error': 'Incidencia no encontrada'}), 404

        if origen == 'orden':
            row = sp_uno(cursor, 'sp_tracking_detalle_incidencia_orden', [int(incidencia_id)])
        else:
            row = sp_uno(cursor, 'sp_obtener_incidencia_envio', [int(incidencia_id)])

        if not row:
            return jsonify({'error': 'Incidencia no encontrada'}), 404
        row['origen'] = origen
        return jsonify(row), 200
    except Exception as e:
        return jsonify({'error': f'Error DB local: {str(e)}'}), 500
    finally:
        if cursor:
            try: cursor.close()
            except: pass
        if conn:
            try: conn.close()
            except: pass

@tracking_bp.route('/evidencia-file/<path:ruta_relativa>')
def servir_evidencia(ruta_relativa):
    upload_root = get_upload_root()
    ruta_relativa = ruta_relativa.replace('\\', '/')
    safe_path = os.path.normpath(os.path.join(upload_root, ruta_relativa))
    if not safe_path.startswith(os.path.normpath(upload_root)):
        abort(403)
    directorio, archivo = os.path.split(safe_path)
    print("Buscando en:", safe_path, "existe?", os.path.exists(safe_path))
    return send_from_directory(directorio, archivo, as_attachment=True)

def _obtener_factura_firmada(cursor, order_id):
    try:
        facturas = sp_todos(cursor, 'sp_listar_evidencias_pedido', [order_id, 'FOTO_FACTURA', None])
        row = facturas[-1] if facturas else None   # la más reciente (id mayor)
        if not row:
            return None
        ruta = row['ruta_archivo'].replace('\\', '/').lstrip('uploads/')
        return f"/api/tracking/evidencia-file/{ruta}"
    except Exception as e:
        print(f"Error al obtener factura firmada: {e}")
        return None

def _obtener_evidencias(cursor, order_id):
    """Obtiene todas las evidencias de la orden, agrupadas por tipo."""
    tipos_validos = ['ANTES_PESO', 'DESPUES_PESO', 'FOTO_FACTURA', 'FOTO_ENTREGA']
    evidencias = {tipo: [] for tipo in tipos_validos}
    try:
        rows = sp_todos(cursor, 'sp_listar_evidencias_pedido', [order_id, None, None])
        for r in rows:
            ruta = (r['ruta_archivo'] or '').replace('\\', '/').lstrip('uploads/')
            if not ruta:
                continue
            url = f"/api/tracking/evidencia-file/{ruta}"
            tipo = r['tipo']
            evidencias.setdefault(tipo, []).append(url)
        return evidencias
    except Exception as e:
        print(f"⚠️ Error al obtener evidencias para la orden {order_id}: {e}")
        return evidencias

def _obtener_cajas(cursor, order_id):
    """Obtiene las cajas/pallets de la orden y los productos que contienen."""
    try:
        rows = sp_todos(cursor, 'sp_tracking_cajas_pedido', [order_id])
        cajas_dict = {}
        
        for r in rows:
            caja_id = r['id_pedido_caja']
            if caja_id not in cajas_dict:
                es_pallet = bool(r['es_pallet'])
                
                if es_pallet:
                    nombre_contenedor = r['nombre_pallet'] or "Genérico"
                    tipo_contenedor = "Pallet"
                else:
                    nombre_contenedor = r['nombre_caja'] or "Genérico"
                    tipo_contenedor = r['tipo_contenedor'] or "Caja"
                
                cajas_dict[caja_id] = {
                    'id_caja': caja_id,
                    'numero_caja': r['numero_caja'] or caja_id,
                    'nombre_contenedor': nombre_contenedor,
                    'tipo': tipo_contenedor,
                    'parent_bulto_id': r['parent_bulto_id'],
                    'guia_asignada': r['guia_asignada'], # NUEVO: Lo mandamos al Front-End
                    'items': []
                }
            
            cajas_dict[caja_id]['items'].append({
                'sku': r['product_sku'],
                'descripcion': r['description'],
                'cantidad': int(r['cantidad'])
            })
            
        return list(cajas_dict.values())
        
    except Exception as e:
        print(f"⚠️ Error SQL al obtener las cajas para la orden {order_id}: {e}")
        return []
@tracking_bp.route('/guia-contenido/<guia>', methods=['GET'])
def contenido_por_guia(guia):
    """Devuelve las cajas/pallets y productos vinculados a una guía de paquetería."""
    conn, cursor = None, None
    try:
        conn   = conectar_db()
        cursor = conn.cursor(dictionary=True)

        rows = sp_todos(cursor, 'sp_tracking_contenido_por_guia', [guia])

        cajas = {}
        for r in rows:
            cid = r['id_pedido_caja']
            if cid not in cajas:
                cajas[cid] = {
                    'numero_caja': r['numero_caja'],
                    'tipo':        'Pallet' if r['es_pallet'] else 'Caja',
                    'items':       []
                }
            cajas[cid]['items'].append({
                'sku':         r['product_sku'],
                'descripcion': r['description'],
                'cantidad':    int(r['cantidad'])
            })

        return jsonify({'success': True, 'cajas': list(cajas.values())}), 200

    except Exception as e:
        return jsonify({'success': False, 'message': f'Error DB local: {str(e)}'}), 500
    finally:
        if cursor:
            try: cursor.close()
            except: pass
        if conn:
            try: conn.close()
            except: pass