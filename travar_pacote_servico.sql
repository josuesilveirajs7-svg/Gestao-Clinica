-- =====================================================================
-- PACOTE TRAVADO NO SERVIÇO: pacotes antigos sem serviço ganham o serviço
-- cujo nome aparece no nome do pacote (só quando existe um único igual).
-- Na agenda, escolhendo o pacote o serviço fica travado nele.
-- Pode rodar quantas vezes quiser.
-- =====================================================================
update pacotes_paciente pk set servico_id = s.id
  from servicos s
 where pk.servico_id is null and s.clinica_id = pk.clinica_id
   and pk.nome ilike '%' || s.nome || '%'
   and (select count(*) from servicos s2 where s2.clinica_id = pk.clinica_id and pk.nome ilike '%' || s2.nome || '%') = 1;

select pk.nome as pacote, s.nome as servico_travado
from pacotes_paciente pk left join servicos s on s.id = pk.servico_id
where not coalesce(pk.cancelado, false) order by pk.nome;
