-- Identifica una intención de creación por ciudadano, sin confiar en un UID enviado.
alter table public.solicitudes add column operacion_id uuid;
alter table public.solicitudes
 add constraint solicitudes_ciudadano_operacion_unica unique (ciudadano_uid, operacion_id);

create function public.crear_solicitud_idempotente(
 operacion_id uuid, materiales public.tipo_material[], descripcion text default null,
 direccion text default null, latitud double precision default null, longitud double precision default null)
returns public.solicitudes language plpgsql security definer set search_path = '' as $$
declare s public.solicitudes; normalizados public.tipo_material[];
begin
 if private.rol_actual() is distinct from 'CIUDADANO'::public.rol_usuario then
  raise exception 'No autorizado' using errcode = '42501';
 end if;
 if crear_solicitud_idempotente.operacion_id is null
    or crear_solicitud_idempotente.materiales is null
    or cardinality(crear_solicitud_idempotente.materiales) < 1
    or array_position(crear_solicitud_idempotente.materiales,null) is not null then
  raise exception 'Operación y materiales requeridos' using errcode = '22023';
 end if;
 if char_length(crear_solicitud_idempotente.descripcion) > 250 then
  raise exception 'Descripción supera 250 caracteres' using errcode = '22023';
 end if;
 select array_agg(distinct m order by m) into normalizados
 from unnest(crear_solicitud_idempotente.materiales) m;
 -- La restricción única espera una transacción concurrente con la misma intención.
 insert into public.solicitudes(ciudadano_uid,operacion_id,descripcion_material,direccion,latitud,longitud)
 values (auth.uid(),crear_solicitud_idempotente.operacion_id,
  nullif(btrim(crear_solicitud_idempotente.descripcion),''),
  crear_solicitud_idempotente.direccion,crear_solicitud_idempotente.latitud,
  crear_solicitud_idempotente.longitud)
 on conflict on constraint solicitudes_ciudadano_operacion_unica do nothing
 returning * into s;
 if found then
  insert into public.solicitud_materiales(solicitud_id,tipo_material)
  select s.id, unnest(normalizados);
  return s;
 end if;
 select * into s from public.solicitudes
  where ciudadano_uid = auth.uid() and solicitudes.operacion_id = crear_solicitud_idempotente.operacion_id;
 if not found then raise exception 'Resultado no confirmado' using errcode = '40001'; end if;
 if s.descripcion_material is distinct from nullif(btrim(crear_solicitud_idempotente.descripcion),'')
    or s.direccion is distinct from crear_solicitud_idempotente.direccion
    or s.latitud is distinct from crear_solicitud_idempotente.latitud
    or s.longitud is distinct from crear_solicitud_idempotente.longitud
    or (select array_agg(tipo_material order by tipo_material) from public.solicitud_materiales
        where solicitud_id = s.id) is distinct from normalizados then
  raise exception 'Identificador reutilizado con datos distintos' using errcode = '22023';
 end if;
 return s;
end $$;
revoke all on function public.crear_solicitud_idempotente(uuid,public.tipo_material[],text,text,double precision,double precision)
 from public,anon,authenticated;
grant execute on function public.crear_solicitud_idempotente(uuid,public.tipo_material[],text,text,double precision,double precision)
 to authenticated;
