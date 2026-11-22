from flask import Blueprint, render_template, jsonify
from flask_login import login_required
import mysql
from db.db import conectar_db


operador_podium = Blueprint('operador_podium', __name__, url_prefix='/operador')


@operador_podium.route('/podium_ver', methods=['GET'])
@login_required
def ver_podium():
    return render_template('podium/podium.html')

# Ruta para mostrar el podium de operadores
@operador_podium.route('/podium')
@login_required
def podium():
    conn = None
    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        cursor.callproc('sp_obtener_puntaje_operadores')

        resultados_podium = []

        for result in cursor.stored_results():
            rows = result.fetchall()
            for row in rows:
                resultados_podium.append({
                    "nombre": row["nombre"],
                    "apellido": row["apellido"],
                    "puntaje_total": row["puntaje_total"]
                })

        return jsonify(resultados_podium), 200

    except mysql.connector.Error as err:
        return jsonify({"error": str(err)}), 500

    finally:
        if conn:
            conn.close()

@operador_podium.route('/historial_ver', methods=['GET'])
@login_required
def ver_historial():
    return render_template('podium/historial.html')

@operador_podium.route('/historial')
@login_required
def historial():
    conn = None
    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        cursor.callproc('sp_obtener_historial_puntos')

        resultados_historial = []

        for result in cursor.stored_results():
            rows = result.fetchall()
            for row in rows:
                resultados_historial.append({
                    "nombre": row["nombre"],
                    "apellido": row["apellido"],
                    "periodo_inicio": str(row["periodo_inicio"]),
                    "periodo_fin": str(row["periodo_fin"]),
                    "puntaje_periodo": float(row["puntaje_periodo"]),
                    "puntaje_acumulado": float(row["puntaje_acumulado"])
                })

        return jsonify(resultados_historial), 200

    except mysql.connector.Error as err:
        return jsonify({"error": str(err)}), 500

    finally:
        if conn:
            conn.close()