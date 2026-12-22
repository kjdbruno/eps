import { store } from 'quasar/wrappers'
import { createPinia } from 'pinia'
import { createPersistedState } from 'pinia-plugin-persistedstate'
import { STORAGE_PREFIX } from 'src/utils/appBase'

/*
 * If not building with SSR mode, you can
 * directly export the Store instantiation;
 *
 * The function below can be async too; either use
 * async/await or return a Promise which resolves
 * with the Store instance.
 */

export default store((/* { ssrContext } */) => {
  const pinia = createPinia()
  // the keys carry a prefix: the citizen portal at the same address has stores of the same names (see src/utils/appBase.js)
  pinia.use(createPersistedState({ key: (id) => `${STORAGE_PREFIX}${id}` }))
  // You can add Pinia plugins here
  // pinia.use(SomePiniaPlugin)

  return pinia
})
