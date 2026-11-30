StartupEvents.registry('item', event => {
  const denominations = [
    ['moneda_1_euro', 'Moneda de 1 €'],
    ['moneda_2_euros', 'Moneda de 2 €'],
    ['billete_5_euros', 'Billete de 5 €'],
    ['billete_10_euros', 'Billete de 10 €'],
    ['billete_20_euros', 'Billete de 20 €'],
    ['billete_50_euros', 'Billete de 50 €'],
    ['billete_100_euros', 'Billete de 100 €'],
    ['billete_200_euros', 'Billete de 200 €'],
    ['billete_500_euros', 'Billete de 500 €']
  ]

  denominations.forEach(([id, label]) => {
    const origin = id.startsWith('moneda_') ? 'Acuñada' : 'Impreso'
    event.create(id)
      .displayName(label)
      .tooltip(`§7${label}. ${origin} en Valystria City antes del brote.`)
  })
})
