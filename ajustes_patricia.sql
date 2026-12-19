-- Patrícia Castro Fisioterapia: fisioterapia com 50 min + serviço "Upgrade" de 20 min
-- Pode rodar mais de uma vez.
update servicos s set duracao_min = 50
from categorias c, clinicas k
where s.categoria_id = c.id and c.clinica_id = k.id and k.apelido = 'patricia-castro'
  and c.nome ilike '%fisio%';

insert into categorias (clinica_id, nome, ordem)
select k.id, 'Upgrade', 99 from clinicas k
where k.apelido = 'patricia-castro'
  and not exists (select 1 from categorias c where c.clinica_id = k.id and c.nome = 'Upgrade');

insert into servicos (clinica_id, categoria_id, nome, descricao, duracao_min, modalidades, ativo)
select k.id, c.id, 'Upgrade', 'Complemento para o seu atendimento. O tipo de upgrade é escolhido na hora.', 20, array['clinica','domicilio'], true
from clinicas k join categorias c on c.clinica_id = k.id and c.nome = 'Upgrade'
where k.apelido = 'patricia-castro'
  and not exists (select 1 from servicos s where s.clinica_id = k.id and s.nome = 'Upgrade');
