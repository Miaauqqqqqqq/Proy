functor
import
   Application
   System
define
   %% --- Catálogo fijo de salas ---
   Rooms = [sala(id:1 cap:10 equip:[proyector])
            sala(id:2 cap:4  equip:[pizarra])
            sala(id:3 cap:20 equip:[proyector video])]

   %% --- Secuencia de solicitudes de ejemplo ---
   Requests = [req(franja:1 asistentes:8  equip:[proyector])
               req(franja:1 asistentes:3  equip:[pizarra])
               req(franja:1 asistentes:15 equip:[proyector video])
               req(franja:2 asistentes:5  equip:[proyector])]

   %% Una sala satisface la solicitud si tiene capacidad suficiente
   %% y contiene todo el equipamiento pedido.
   fun {Satisfies R Req}
      R.cap >= Req.asistentes andthen
      {List.all Req.equip fun {$ E} {List.member E R.equip} end}
   end

   %% Occ es la lista de pares Franja#IdSala ya ocupados hasta el momento.
   fun {Occupied Franja SalaId Occ}
      {List.some Occ fun {$ O} O.1==Franja andthen O.2==SalaId end}
   end

   %% Busca, en orden, la primera sala del catálogo que satisface la
   %% solicitud y no está ocupada en esa franja.
   fun {FindRoom Req Occ}
      {List.foldL Rooms
       fun {$ Acc R}
          if Acc \= unit then Acc
          elseif {Satisfies R Req} andthen {Not {Occupied Req.franja R.id Occ}}
          then R
          else unit
          end
       end unit}
   end

   %% Procesa el flujo de solicitudes de forma recursiva, acumulando
   %% aceptadas/rechazadas y la ocupación vigente.
   fun {Assign Reqs Occ Aceptadas Rechazadas}
      case Reqs
      of nil then
         aceptadas(Aceptadas) # rechazadas(Rechazadas)
      [] Req|Rest then
         R = {FindRoom Req Occ}
      in
         if R \= unit then
            %% --- PUNTO 2 (concepto diferencial) -----------------------
            %% No hay estado con nombre mutable: cada asignación crea
            %% una NUEVA variable de ocupación (NuevaOcc), en vez de
            %% mutar una tabla compartida. El "estado" avanza como una
            %% cadena de variables dataflow ligadas una sola vez cada una.
            %% ------------------------------------------------------------
            NuevaOcc = (Req.franja#R.id)|Occ
         in
            {Assign Rest NuevaOcc (R.id|Aceptadas) Rechazadas}
         else
            {Assign Rest Occ Aceptadas (Req|Rechazadas)}
         end
      end
   end

   %% --- PUNTO 1 (concepto diferencial) -----------------------------
   %% Resultados es una variable dataflow de asignación única.
   %% El hilo que la LIGA (este `thread`) corre concurrentemente con el
   %% resto del programa; el hilo principal, más abajo, LEE Resultados
   %% y se bloquea automáticamente hasta que quede ligada.
   %% ------------------------------------------------------------------
   local Resultados in
      thread
         Resultados = {Assign Requests nil nil nil}
      end

      %% --- PUNTO 3 (concepto diferencial) -------------------------------
      %% Este `case` intenta hacer pattern-matching sobre Resultados: si el
      %% hilo de arriba todavía no la ha ligado, este hilo principal queda
      %% suspendido ("dataflow blocking") hasta que se ligue.
      %% ------------------------------------------------------------------
      case Resultados
      of aceptadas(A) # rechazadas(Rz) then
         {System.showInfo "Aceptadas (IDs de sala, en orden inverso de asignacion):"}
         {System.printInfo "  "} {System.show A}
         {System.showInfo "Rechazadas:"}
         {System.printInfo "  "} {System.show Rz}
      end

      {Application.exit 0}
   end
end