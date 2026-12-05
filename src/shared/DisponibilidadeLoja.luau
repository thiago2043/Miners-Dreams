return function(item, ascensoes)
  ascensoes = ascensoes or 0
  return item ~= nil and not (item.Obtencao or item.Renascimento or item.Receita)
    and (not item.AntesDaAscensao or ascensoes == 0)
    and ascensoes >= (item.AscensoesMinimas or 0)
end