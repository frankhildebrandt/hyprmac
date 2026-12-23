/** A small sign in the corner while something is on its way. The page fades it in only after a moment. */
export function loadingSign(element) {
  let waiting = 0

  function count(change) {
    waiting += change
    element.classList.toggle('shown', waiting > 0)
  }

  /** Show the sign until the work has ended, however it ends. */
  return async work => {
    count(1)
    try {
      return await work
    } finally {
      count(-1)
    }
  }
}
