--****************************************************______CASO1______********************************************************
--SE APLICA VARIABLE DE SUSTITUCION PARA INGRESO DE RUN DE CLIENTE A BUSCAR EL CUAL NO DEBE CONTENER PUNTOS NI DIGITO VERIFICADOR
--RUN#1  21242003
--RUN#2  22176845
--RUN#3  18858542
--RUN#4  21300628
--RUN#5  22558061


--VARIBLES BIND PARA INGRESO PARAMETRICO DE DATOS*****************
-- pe_cat"1,2,3" = REPRESENTA EL MONTO DE ADICION POR CADA 100.000.  
-- m_base_cal = MONTO MINIMO SOBRE EL CUAL SE OBTIENEN PUNTOS SUMA
-- psuma = MONTO BASE OBTENIDO EN PUNTOS PARA TODO CLIENTE SOBRE 100.000
-- b_ran(base,medio,alto) = RANGOS PARA CALCULO DE PESOS EXTRAS)
  
VAR b_m_base_cal NUMBER;
VAR b_psuma NUMBER;
VAR b_pe_cat1 NUMBER;
VAR b_pe_cat2 NUMBER;
VAR b_pe_cat3 NUMBER;
VAR b_ran_base NUMBER;
VAR b_ran_medio NUMBER;
VAR b_ran_alto NUMBER ;
VAR b_run_buscado NUMBER;

EXEC :b_psuma := 1200;
EXEC :b_m_base_cal := 100000;
EXEC :b_pe_cat1 := 100;
EXEC :b_pe_cat2 := 300;
EXEC :b_pe_cat3 := 550;
EXEC :b_ran_base := 1000000;
EXEC :b_ran_medio := 1000001;
EXEC :b_ran_alto := 3000000;
EXEC :b_run_buscado := &run;


--INICIO BLOQUE PL/SQL
DECLARE
    --excepcion personalizada
    e_no_encontrado EXCEPTION ;
    
    --variables para almacenar los datos preparados en las tablas
    v_nro_cliente cliente.nro_cliente%TYPE;
    v_run_cliente VARCHAR2(15);
    v_nombre_cliente VARCHAR2(50);
    v_tipo_cliente cliente.tipo_cliente%TYPE;
    v_monto_solic_creditos NUMBER(10);
    v_monto_pesos_todosuma NUMBER(8);
    
    --variables para calculo de pesos
    v_multiplo NUMBER(2);
    v_puntos_suma NUMBER(7);
    
BEGIN
--SELECT SIMPLE PARA OBTENCION DE DATOS FORMATEADOS E INSERCION
    SELECT 
        c.nro_cliente AS NRO_CLIENTE,
        TO_CHAR(c.numrun,'999G999G999')||'-'||c.dvrun AS RUN_CLIENTE,
        c.pnombre||' '||c.snombre||' '||c.appaterno||' '||c.apmaterno AS NOMBRE_CLIENTE,
        tc.nombre_tipo_cliente AS TIPO_CLIENTE,
        SUM(cc.monto_solicitado) AS MONTO_SOLIC_CREDITOS
    INTO v_nro_cliente,v_run_cliente,v_nombre_cliente,v_tipo_cliente,v_monto_solic_creditos   
    FROM cliente c
    INNER JOIN tipo_cliente tc ON c.cod_tipo_cliente = tc.cod_tipo_cliente
    INNER JOIN credito_cliente cc ON c.nro_cliente = cc.nro_cliente
    WHERE EXTRACT(YEAR FROM cc.fecha_solic_cred) = (EXTRACT(YEAR FROM SYSDATE)-1)
    GROUP BY c.nro_cliente,c.dvrun,c.numrun,c.pnombre,c.snombre,c.appaterno,c.apmaterno,tc.nombre_tipo_cliente
    HAVING TO_CHAR(c.numrun) = :b_run_buscado;
    
    --OBTENCION DEL MULTIPLO EN CANTIDAD DE BLOQUES DE 100000 SOBRE EL CREDITO PARA CALCULO PESOS TODOSUMA
    v_multiplo := v_monto_solic_creditos / :b_m_base_cal;
    
    --CALCULO DE LOS PUNTOS BASE PARA TODO CLIENTE
    v_puntos_suma := v_multiplo*:b_psuma;

    --CALCULO DE PUNTOS EXTRAS PARA CLIENTES INDEPENDIENTES
    /*CALCULO DE TRAMOS DE TRABAJADORES INDEPENDIENTES. SE DETECTA INCONSISTENCIA, SI UN CLIENTE TIENE UN MONTO DE CREDITO IGUAL A
    1.000.000 , ESTE NO CALZARA EN NINGÚN TRAMO QUEDANDO SIN PUNTOS EXTRAS*/
    IF v_tipo_cliente = 'Trabajadores independientes' THEN 
        IF v_monto_solic_creditos < :b_ran_base THEN 
            v_monto_pesos_todosuma := (:b_pe_cat1 * v_multiplo) + v_puntos_suma;
        ELSIF v_monto_solic_creditos BETWEEN :b_ran_medio AND :b_ran_alto THEN
            v_monto_pesos_todosuma := (:b_pe_cat2 * v_multiplo) + v_puntos_suma;
        ELSIF v_monto_solic_creditos > :b_ran_alto THEN
            v_monto_pesos_todosuma := (:b_pe_cat3 * v_multiplo) + v_puntos_suma;
        ELSE v_monto_pesos_todosuma := v_puntos_suma;
        END IF;
    ELSE v_monto_pesos_todosuma := v_puntos_suma;    
    END IF;    


--INSERT DE LOS VALORES OBTENIDOS DE LA CONSULTA EN LA TABLA "CLIENTES_TODOSUMA" 
    INSERT INTO PRY2206_P1.cliente_todosuma
        (nro_cliente,run_cliente,nombre_cliente,tipo_cliente,monto_solic_creditos,monto_pesos_todosuma)
    VALUES (v_nro_cliente,v_run_cliente,v_nombre_cliente,v_tipo_cliente,v_monto_solic_creditos,v_monto_pesos_todosuma);
               
    
    --SI NO SE MODIFICAN FILAS, LANZA EXCEPCION            
    IF SQL%ROWCOUNT = 0 THEN
        RAISE e_no_encontrado;
    END IF;

    --CONTROL DE EXCEPCION CLIENTE NO ENCONTRADO E IMPRESION DE MENSAJE.
    --EL ROLLBACK ES PARA QUE NO QUEDEN DATOS INCOMPLETOS SOBRE LOS CUALES SE PUEDA HACER COMMIT.
    EXCEPTION
        WHEN e_no_encontrado THEN
        DBMS_OUTPUT.PUT_LINE('ERROR: El RUN está mal ingresado o el cliente no existe.');
        ROLLBACK;
END;
/


--SELECT SIMPLE PARA VISUALIZACION Y PRUEBAS DE LA TABLA "CLIENTE_TODOSUMA"
SELECT *
FROM cliente_todosuma
ORDER BY 5 DESC;
 


--****************************************************______CASO2______********************************************************
--PARA LAS SIGUIENTES EJECUCIONES  SE UTILIZARA LA SIGUIENTE TABLA DE DATOS.
--  NRO_CLIENTE           NUM_SOLIC_CREDITO            CANTIDAD DE CUOTAS 
--       5                     2001                             2
--      67                     3004                             1
--      13                     2004                             1


VAR b_numero_cliente NUMBER;
VAR b_num_solic_cred NUMBER;
VAR b_cant_cuotas NUMBER;
VAR b_tasa1_chipo NUMBER; 
VAR b_tasa2_chipo NUMBER; 
VAR b_tasa_ccons NUMBER; 
VAR b_tasa_cauto NUMBER;

EXEC :b_numero_cliente := &numero_cliente;
EXEC :b_num_solic_cred := &numero_solicitud_credito;
EXEC :b_cant_cuotas := &cantidad_de_cuotas;
EXEC :b_tasa1_chipo := 0;
EXEC :b_tasa2_chipo := 1.005;
EXEC :b_tasa_ccons := 1.001;
EXEC :b_tasa_cauto := 1.002;


DECLARE
    v_cant_cuotas NUMBER(3);
    v_fec_fin_cred DATE;
    v_fec_ini_cred DATE;
    v_monto_cuota NUMBER(10):=0;
    v_monto_nueva_cuota NUMBER(10);
    v_cant_creditos NUMBER(3);
    v_cod_credito NUMBER(1);
    v_monto_condonacion NUMBER(10) :=0;
    v_fecha_venc_cuota DATE;
    v_fecha_pago_cuota DATE;
    
BEGIN 
     -- OBTENCION Y ASIGNACION DE LA CANTIDAD DE CREDITOS SOLICITADOS EL AÑO PASADO
     SELECT 
        COUNT(*)
     INTO v_cant_creditos   
     FROM credito_cliente 
     WHERE EXTRACT(YEAR FROM fecha_solic_cred) = (EXTRACT(YEAR FROM SYSDATE)-1) AND
        nro_cliente = :b_numero_cliente;

    -- OBTENCION Y ASIGNACION DE: CANTIDAD DE CUOTAS, FECHA INICIO CREDITO, VALOR CUOTA, COD CREDITO Y
    -- LAS ULTIMAS FECHAS DE PAGO Y VENCIMIENTO DE CUOTAS. 
    SELECT 
        cc.total_cuotas_credito, --total de cuotas
        cc.fecha_otorga_cred, -- fecha inicio + cant cuotas como month para fecha termino
        MIN(ce.valor_cuota), --valor de la cuota
        c.cod_credito,
        MAX(ce.fecha_venc_cuota),
        MAX(ce.fecha_pago_cuota)
    INTO v_cant_cuotas, v_fec_ini_cred, v_monto_cuota , v_cod_credito, v_fecha_venc_cuota, v_fecha_pago_cuota   
    FROM credito_cliente cc
    INNER JOIN cuota_credito_cliente ce
        ON cc.nro_solic_credito = ce.nro_solic_credito
    INNER JOIN credito c ON c.cod_credito = cc.cod_credito    
    WHERE EXTRACT(YEAR FROM cc.fecha_solic_cred) = (EXTRACT(YEAR FROM SYSDATE)-1) AND
        cc.nro_cliente = :b_numero_cliente AND cc.nro_solic_credito = :b_num_solic_cred
    GROUP BY cc.total_cuotas_credito,cc.fecha_otorga_cred, c.cod_credito;
    
    --CALCULO DE FECHA VENCIMIENTO DEL CREDITO
    v_fec_fin_cred := ADD_MONTHS(v_fec_ini_cred, v_cant_cuotas);
    
    
    --CALCULO NUEVA CUOTA CON BLOQUES CONDICIONALES 
    IF v_cod_credito = 1 THEN  
        IF :b_cant_cuotas = 1 THEN v_monto_nueva_cuota := v_monto_cuota;
        ELSIF :b_cant_cuotas = 2 THEN v_monto_nueva_cuota := v_monto_cuota*:b_tasa2_chipo;
        END IF;
    ELSIF v_cod_credito = 2 THEN
        IF :b_cant_cuotas = 1 THEN v_monto_nueva_cuota := v_monto_cuota*:b_tasa_ccons;
        END IF;
    ELSIF v_cod_credito = 3 THEN
        IF :b_cant_cuotas = 1 AND v_cant_creditos > 1 THEN v_monto_nueva_cuota := (v_monto_cuota-v_monto_cuota);
            ELSIF :b_cant_cuotas = 1 THEN v_monto_nueva_cuota := v_monto_cuota*:b_tasa_cauto;
        END IF;  
    END IF;
    
    
    --BLOQUE PARA ACTUALIZACION DEL CREDITO APLAZADO (CREDITO_CLIENTE)
    -- SE ACTUALIZA LA CANTIDAD DE CUOTAS.
    UPDATE PRY2206_P1.credito_cliente
    SET total_cuotas_credito = v_cant_cuotas + :b_cant_cuotas 
    WHERE nro_cliente = :b_numero_cliente AND nro_solic_credito = :b_num_solic_cred;
    COMMIT;
 
    
    --BLOQUE PARA INSERTAR CUOTA ADICIONAL EN CREDITO  (CUOTA_CREDITO_CLIENTE)
    FOR i IN 1 .. :b_cant_cuotas LOOP 
    IF i = 1 THEN 
    INSERT INTO PRY2206_P1.cuota_credito_cliente
        (nro_solic_credito, nro_cuota, fecha_venc_cuota, valor_cuota, fecha_pago_cuota, monto_pagado
        , saldo_por_pagar, cod_forma_pago)
    VALUES (:b_num_solic_cred, (v_cant_cuotas+i), ADD_MONTHS(v_fecha_venc_cuota,i),(v_monto_nueva_cuota), 
        NULL, NULL, NULL, NULL);
    ELSIF I>1 THEN INSERT INTO PRY2206_P1.cuota_credito_cliente
        (nro_solic_credito, nro_cuota, fecha_venc_cuota, valor_cuota, fecha_pago_cuota, monto_pagado
        , saldo_por_pagar, cod_forma_pago)
    VALUES (:b_num_solic_cred, (v_cant_cuotas+i), ADD_MONTHS(v_fecha_venc_cuota,i),v_monto_nueva_cuota, 
        NULL, NULL, NULL, NULL);
         
    END IF;      
    END LOOP ;
    
    COMMIT;
END;
/
