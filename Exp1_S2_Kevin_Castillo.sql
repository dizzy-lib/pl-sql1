-- Se declara la variable para evitar el error SP2-0552
VARIABLE b_fecha_proceso VARCHAR2(20);

-- Se asigna un valor por defecto para la ejecución (Paramétrico).
EXEC :b_fecha_proceso := '30/06/2026';

SET SERVEROUTPUT ON;

DECLARE
    -- Uso de variable Bind para la fecha, convertida a DATE
    -- Se asume que :b_fecha_proceso se pasa en formato 'DD/MM/YYYY'
    v_fecha_proceso DATE := TO_DATE(:b_fecha_proceso, 'DD/MM/YYYY');
    
    -- Variables escalares usando %TYPE (Requerimiento b)
    v_nombre_usuario USUARIO_CLAVE.nombre_usuario%TYPE;
    v_clave_usuario  USUARIO_CLAVE.clave_usuario%TYPE;
    v_sueldo         EMPLEADO.sueldo_base%TYPE;
    v_run            EMPLEADO.numrun_emp%TYPE;
    v_dv             EMPLEADO.dvrun_emp%TYPE;
    v_pnombre        EMPLEADO.pnombre_emp%TYPE;
    v_appaterno      EMPLEADO.appaterno_emp%TYPE;
    v_apmaterno      EMPLEADO.apmaterno_emp%TYPE;
    v_id_emp         EMPLEADO.id_emp%TYPE;
    v_fecha_contrato EMPLEADO.fecha_contrato%TYPE;
    v_fecha_nac      EMPLEADO.fecha_nac%TYPE;
    
    -- Otras variables
    v_marital_status ESTADO_CIVIL.nombre_estado_civil%TYPE;
    v_counter        NUMBER := 0;
    v_total_emps     NUMBER;
    v_user_root      VARCHAR2(100);
    v_years_worked   NUMBER;
    v_birth_year     NUMBER;
    v_surname_part   VARCHAR2(10);
    v_full_name      USUARIO_CLAVE.nombre_empleado%TYPE;

BEGIN
    -- Requerimiento g) TRUNCAR la tabla antes de ejecutar
    EXECUTE IMMEDIATE 'TRUNCATE TABLE USUARIO_CLAVE';

    -- Obtener total de empleados para validación final
    SELECT COUNT(*) INTO v_total_emps FROM EMPLEADO WHERE id_emp BETWEEN 100 AND 320;

    -- Requerimiento a) Iteración de empleados
    FOR r_emp IN (
        SELECT e.id_emp, e.numrun_emp, e.dvrun_emp, e.pnombre_emp, e.appaterno_emp, e.apmaterno_emp,
               e.sueldo_base, e.fecha_contrato, e.fecha_nac, ec.nombre_estado_civil
        FROM EMPLEADO e
        JOIN ESTADO_CIVIL ec ON e.id_estado_civil = ec.id_estado_civil
        WHERE e.id_emp BETWEEN 100 AND 320
        ORDER BY e.id_emp ASC
    ) LOOP
        -- Asignación de variables locales
        v_id_emp := r_emp.id_emp;
        v_run := r_emp.numrun_emp;
        v_dv := r_emp.dvrun_emp;
        v_pnombre := r_emp.pnombre_emp;
        v_appaterno := r_emp.appaterno_emp;
        v_apmaterno := r_emp.apmaterno_emp;
        v_sueldo := r_emp.sueldo_base;
        v_fecha_contrato := r_emp.fecha_contrato;
        v_fecha_nac := r_emp.fecha_nac;
        v_marital_status := UPPER(r_emp.nombre_estado_civil);
        
        -- Construcción nombre completo para la tabla
        v_full_name := SUBSTR(v_pnombre || ' ' || v_appaterno || ' ' || v_apmaterno, 1, 60);

        -- ==========================================
        -- GENERACIÓN NOMBRE DE USUARIO
        -- ==========================================
        -- a) Primera letra estado civil (minúscula)
        v_user_root := LOWER(SUBSTR(v_marital_status, 1, 1));
        
        -- b) tres primeras letras del primer nombre
        v_user_root := v_user_root || SUBSTR(v_pnombre, 1, 3);
        
        -- c) El largo de su primer nombre
        v_user_root := v_user_root || LENGTH(v_pnombre);
        
        -- d) Un ASTERISCO
        v_user_root := v_user_root || '*';
        
        -- e) El último dígito de su sueldo base
        v_user_root := v_user_root || MOD(v_sueldo, 10);
        
        -- f) El dígito verificador del run
        v_user_root := v_user_root || v_dv;
        
        -- g) Los años que lleva trabajando (cálculo paramétrico con fecha proceso)
        v_years_worked := TRUNC(MONTHS_BETWEEN(v_fecha_proceso, v_fecha_contrato) / 12);
        v_user_root := v_user_root || v_years_worked;
        
        -- h) Si lleva menos de 10 años, agrega X
        IF v_years_worked < 10 THEN
            v_user_root := v_user_root || 'X';
        END IF;

        v_nombre_usuario := v_user_root;

        -- ==========================================
        -- GENERACIÓN CLAVE DE USUARIO
        -- ==========================================
        v_clave_usuario := '';
        
        -- a) El tercer dígito del run
        v_clave_usuario := SUBSTR(TO_CHAR(v_run), 3, 1);
        
        -- b) El año de nacimiento aumentado en dos
        v_birth_year := TO_NUMBER(TO_CHAR(v_fecha_nac, 'YYYY'));
        v_clave_usuario := v_clave_usuario || (v_birth_year + 2);
        
        -- c) Los tres últimos dígitos del sueldo base disminuido en uno
        -- Se asume operación matemática sobre el nro formado por los últimos 3 dígitos
        v_clave_usuario := v_clave_usuario || (MOD(v_sueldo, 1000) - 1);
        
        -- d) Dos letras apellido paterno según estado civil
        IF INSTR(v_marital_status, 'CASADO') > 0 OR INSTR(v_marital_status, 'UNION CIVIL') > 0 THEN
             -- casados/AUC: dos primeras
             v_surname_part := LOWER(SUBSTR(v_appaterno, 1, 2));
             
        ELSIF INSTR(v_marital_status, 'DIVORCIADO') > 0 OR INSTR(v_marital_status, 'SOLTERO') > 0 THEN
             -- divorciados/solteros: primera y última
             v_surname_part := LOWER(SUBSTR(v_appaterno, 1, 1) || SUBSTR(v_appaterno, -1));
             
        ELSIF INSTR(v_marital_status, 'VIUDO') > 0 THEN
             -- viudo: antepenúltima y penúltima
             -- Si el apellido es corto (ej: 'LEE'), -3 puede fallar o retornar null si no se maneja, pero asumimos apellidos estándar
             v_surname_part := LOWER(SUBSTR(v_appaterno, -3, 1) || SUBSTR(v_appaterno, -2, 1));
             
        ELSIF INSTR(v_marital_status, 'SEPARADO') > 0 THEN
             -- separado: dos últimas
             v_surname_part := LOWER(SUBSTR(v_appaterno, -2));
        ELSE
             -- Default
             v_surname_part := LOWER(SUBSTR(v_appaterno, 1, 2));
        END IF;
        
        v_clave_usuario := v_clave_usuario || v_surname_part;
        
        -- e) La identificación del empleado (id_emp)
        v_clave_usuario := v_clave_usuario || v_id_emp;
        
        -- f) Mes y año de la base de datos (fecha proceso, paramétrico)
        v_clave_usuario := v_clave_usuario || TO_CHAR(v_fecha_proceso, 'MMYYYY');

        -- INSERTAR EN TABLA (Documentación sentencia SQL)
        /* 
           Se insertan los datos calculados en la tabla de auditoría USUARIO_CLAVE.
           Se utiliza SYSDATE no, sino las variables calculadas.
        */
        INSERT INTO USUARIO_CLAVE (
            id_emp, 
            numrun_emp, 
            dvrun_emp, 
            nombre_empleado, 
            nombre_usuario, 
            clave_usuario
        ) VALUES (
            v_id_emp, 
            v_run, 
            v_dv, 
            v_full_name, 
            v_nombre_usuario, 
            v_clave_usuario
        );

        -- Incrementar contador
        v_counter := v_counter + 1;
        
    END LOOP;

    -- i) Confirmación de la transacción
    -- Se compara contador de iteraciones con total esperado
    IF v_counter = v_total_emps THEN
        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Proceso finalizado con éxito. Empleados procesados: ' || v_counter);
    ELSE
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('Error: No se procesaron todos los empleados. Se procesaron: ' || v_counter || ' de ' || v_total_emps);
    END IF;

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('Error no controlado: ' || SQLERRM);
END;
/
