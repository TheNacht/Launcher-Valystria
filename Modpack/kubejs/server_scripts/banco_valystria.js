const BANK_CARD = 'kubejs:tarjeta_bancaria_valystria'
const BANK_ATM = 'kubejs:cajero_valystria'
const BANK_ACCOUNT_OWNER = 'ValystriaAccountOwner'
const BANK_BALANCE_LIMIT = 1000000000
const BANK_CASH = [
  [1, 'kubejs:moneda_1_euro'],
  [2, 'kubejs:moneda_2_euros'],
  [5, 'kubejs:billete_5_euros'],
  [10, 'kubejs:billete_10_euros'],
  [20, 'kubejs:billete_20_euros'],
  [50, 'kubejs:billete_50_euros'],
  [100, 'kubejs:billete_100_euros'],
  [200, 'kubejs:billete_200_euros'],
  [500, 'kubejs:billete_500_euros']
]

function bankOwner(card) {
  if (String(card.id) !== BANK_CARD) return ''
  const tag = card.getTag()
  return tag == null ? '' : String(tag.getString(BANK_ACCOUNT_OWNER))
}

function bankSharedKey(owner) {
  return 'valystria_bank_shared_' + owner
}

function bankMemberKey(uuid) {
  return 'valystria_bank_membership_' + uuid
}

function bankInviteKey(uuid) {
  return 'valystria_bank_invite_' + uuid
}

function bankDeposit(player, ledger, key) {
  const inventory = player.inventory
  const slots = []
  let total = 0
  for (let index = 0; index < 36; index++) {
    const stack = inventory.getStackInSlot(index)
    const value = BANK_CASH.find(entry => entry[1] === String(stack.id))
    if (value) {
      slots.push(index)
      total += value[0] * stack.count
    }
  }

  if (total === 0) return 'No llevas efectivo de Valystria.'
  const balance = ledger.getInt(key)
  if (balance + total > BANK_BALANCE_LIMIT) return 'El depósito supera el límite de saldo.'
  slots.forEach(index => inventory.setStackInSlot(index, Item.of('minecraft:air')))
  ledger.putInt(key, balance + total)
  player.sendInventoryUpdate()
  return 'Depósito realizado: ' + total + ' €.'
}

function bankWithdraw(player, ledger, key, amount, itemId) {
  const balance = ledger.getInt(key)
  if (balance < amount) return 'Saldo insuficiente.'
  const inventory = player.inventory
  let empty = -1
  let target = -1
  let output = Item.of(itemId)
  for (let index = 0; index < 36; index++) {
    const stack = inventory.getStackInSlot(index)
    if (stack.empty) {
      if (empty === -1) empty = index
    } else if (String(stack.id) === itemId && stack.nbt == null && stack.count < 64) {
      target = index
      output = output.withCount(stack.count + 1)
      break
    }
  }

  if (target === -1) target = empty
  if (target === -1) return 'Inventario lleno. El saldo sigue intacto.'
  inventory.setStackInSlot(target, output)
  ledger.putInt(key, balance - amount)
  player.sendInventoryUpdate()
  return 'Retiro realizado: ' + amount + ' €.'
}

function bankMenu(session, tab, message) {
  const player = session.player
  const server = session.server
  const ledger = session.ledger
  const uuid = session.uuid
  const personalKey = session.personalKey
  const member = String(ledger.getString(bankMemberKey(uuid)))
  const shared = member !== '' && ledger.contains(bankSharedKey(member))
  const account = tab === 'shared' && shared ? bankSharedKey(member) : personalKey
  const title = tab === 'invite' ? 'Banco de Valystria · Invitaciones' :
    (tab === 'shared' ? 'Compartida: ' : 'Personal: ') + ledger.getInt(account) + ' €'

  player.openChestGUI(Text.of(title), 4, gui => {
    // KubeJS shows a temporary copy of the inventory while this menu is open.
    gui.inventoryClicked = () => {}
    function panel(x, y, color) {
      gui.getSlot(x, y).setItem(Item.of('minecraft:' + color + '_stained_glass_pane').withName(Text.of(' ')))
    }
    for (let x = 0; x < 9; x++) {
      panel(x, 0, x === 0 || x === 8 ? 'red' : 'black')
      if (tab !== 'invite') {
        panel(x, 1, 'gray')
        panel(x, 3, x === 0 || x === 8 ? 'red' : 'black')
      }
    }

    function button(x, y, icon, label, action) {
      gui.button(x, y, Item.of(icon), Text.of(label), () => {
        const card = gui.capturedInventory.getItem(session.cardSlot)
        if (bankOwner(card) !== uuid) {
          player.tell('§cCierra el menú y vuelve a abrir el cajero con tu tarjeta.')
          return
        }
        action()
      })
    }

    if (tab === 'invite') {
      button(0, 0, 'minecraft:arrow', 'Volver a la cuenta compartida', () => bankMenu(session, 'shared'))
      let index = 9
      server.players.forEach(other => {
        const recipient = String(other.uuid)
        if (recipient === uuid || ledger.contains(bankMemberKey(recipient)) || index >= 36) return
        const name = String(other.getGameProfile().getName())
        button(index % 9, Math.floor(index / 9), 'minecraft:paper', 'Invitar a ' + name, () => {
          if (String(ledger.getString(bankMemberKey(uuid))) !== uuid) return
          if (ledger.contains(bankMemberKey(recipient))) {
            bankMenu(session, 'shared', 'Ese jugador ya tiene una cuenta compartida.')
            return
          }
          ledger.putString(bankInviteKey(recipient), uuid)
          other.tell('§6Banco de Valystria §8| §fTienes una invitación. Acércate a un cajero para aceptarla.')
          bankMenu(session, 'shared', 'Invitación enviada a ' + name + '.')
        })
        index++
      })
      return
    }

    function transact(operation) {
      // KubeJS restores the real inventory on a server tick after closing.
      // Moving cash in the menu copy would be undone by that restoration.
      player.closeContainer()
      server.scheduleInTicks(2, () => {
        let connected = false
        server.players.forEach(other => {
          if (String(other.uuid) === uuid) connected = true
        })
        if (!connected || !player.isAlive()) return
        if (bankOwner(player.inventory.getStackInSlot(session.cardSlot)) !== uuid) {
          player.tell('§cNo se pudo verificar tu tarjeta. Vuelve a abrir el cajero.')
          return
        }
        if (tab === 'shared' && (String(ledger.getString(bankMemberKey(uuid))) !== member || !ledger.contains(account))) {
          bankMenu(session, 'personal', 'Ya no tienes acceso a esa cuenta.')
          return
        }
        const result = operation()
        player.tell('§6Banco de Valystria §8| §f' + result)
        bankMenu(session, tab, result)
      })
    }

    button(0, 0, 'minecraft:book', 'Cuenta personal', () => bankMenu(session, 'personal'))
    button(4, 0, 'minecraft:gold_ingot', message || 'Saldo: ' + ledger.getInt(account) + ' €', () => bankMenu(session, tab))
    if (shared) {
      button(8, 0, 'minecraft:chest', 'Cuenta compartida', () => bankMenu(session, 'shared'))
    } else {
      button(8, 0, 'minecraft:chest', 'Crear cuenta compartida', () => {
        if (ledger.contains(bankMemberKey(uuid))) {
          bankMenu(session, 'shared')
          return
        }
        ledger.putInt(bankSharedKey(uuid), 0)
        ledger.putString(bankMemberKey(uuid), uuid)
        ledger.remove(bankInviteKey(uuid))
        bankMenu(session, 'shared', 'Cuenta compartida creada.')
      })
    }

    button(4, 1, 'minecraft:lime_dye', 'Depositar todo el efectivo del inventario',
      () => transact(() => bankDeposit(player, ledger, account)))
    BANK_CASH.forEach((entry, col) => {
      const amount = entry[0]
      const itemId = entry[1]
      button(col, 2, itemId, 'Retirar ' + amount + ' €', () => transact(() => bankWithdraw(player, ledger, account, amount, itemId)))
    })

    if (tab === 'shared' && member === uuid) {
      button(8, 3, 'minecraft:writable_book', 'Invitar a un jugador conectado', () => bankMenu(session, 'invite'))
    } else if (tab === 'shared' && shared) {
      button(8, 3, 'minecraft:iron_door', 'Salir de la cuenta compartida', () => {
        if (String(ledger.getString(bankMemberKey(uuid))) === member) ledger.remove(bankMemberKey(uuid))
        bankMenu(session, 'personal', 'Saliste de la cuenta compartida.')
      })
    }
    const invite = String(ledger.getString(bankInviteKey(uuid)))
    if (!shared && invite !== '' && ledger.contains(bankSharedKey(invite))) {
      button(0, 3, 'minecraft:lime_dye', 'Aceptar invitación · autoriza el acceso al saldo común', () => {
        if (!ledger.contains(bankMemberKey(uuid)) && String(ledger.getString(bankInviteKey(uuid))) === invite) {
          ledger.putString(bankMemberKey(uuid), invite)
          ledger.remove(bankInviteKey(uuid))
        }
        bankMenu(session, 'shared')
      })
      button(1, 3, 'minecraft:red_dye', 'Rechazar invitación', () => {
        if (String(ledger.getString(bankInviteKey(uuid))) === invite) ledger.remove(bankInviteKey(uuid))
        bankMenu(session, 'personal')
      })
    }
  })
}

BlockEvents.rightClicked(BANK_ATM, event => {
  if (String(event.hand) !== 'MAIN_HAND') return

  const player = event.player
  const card = event.item

  if (String(card.id) !== BANK_CARD) {
    player.tell('§6Banco de Valystria §8| §fSujeta tu tarjeta bancaria y vuelve a usar el cajero.')
    return event.cancel()
  }

  const uuid = String(player.uuid)
  const key = 'valystria_bank_account_' + uuid
  const ledger = event.server.persistentData
  const tag = card.getOrCreateTag()
  const owner = String(tag.getString(BANK_ACCOUNT_OWNER))

  if (owner !== '' && owner !== uuid) {
    player.tell('§cEsta tarjeta pertenece a otra cuenta.')
    return event.cancel()
  }

  if (!ledger.contains(key)) {
    ledger.putInt(key, 0)
    player.tell('§6Banco de Valystria §8| §aCuenta personal creada.')
  }

  if (owner === '') {
    tag.putString(BANK_ACCOUNT_OWNER, uuid)
    player.tell('§7La tarjeta quedó vinculada a tu cuenta.')
  }

  bankMenu({
    player: player,
    server: event.server,
    ledger: ledger,
    uuid: uuid,
    cardSlot: player.selectedSlot,
    personalKey: key
  }, 'personal')
  return event.cancel()
})
