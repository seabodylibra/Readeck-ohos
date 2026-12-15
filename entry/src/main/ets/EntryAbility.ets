import { UIAbility, Want } from '@kit.AbilityKit'
import { window } from '@kit.ArkUI'
import { systemShare } from '@kit.ShareKit'

export default class EntryAbility extends UIAbility {
  onCreate(want: Want): void { this.receive(want) }
  onNewWant(want: Want): void { this.receive(want) }
  private async receive(want: Want): Promise<void> {
    if (want.action !== 'ohos.want.action.sendData') return
    try {
      const records = (await systemShare.getSharedData(want)).getRecords()
      for (let item of records) {
        const link = (item.content ?? '').match(/https?:\/\/[^\s<>"]+/i)
        if (link) {
          AppStorage.setOrCreate('incoming', link[0])
          return
        }
      }
    } catch { AppStorage.setOrCreate('incoming', '') }
  }
  onWindowStageCreate(stage: window.WindowStage): void {
    stage.loadContent('pages/Index')
  }
}
