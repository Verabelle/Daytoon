// The browser owns only the platform seam. All diary rules and markup live
// in MoonBit (app/*.mbt), compiled into ./vendor/daytoon.js by `npm run build`.
import * as daytoon from './vendor/daytoon.js';

function localDate(date = new Date()) {
  const year = date.getFullYear();
  const month = String(date.getMonth() + 1).padStart(2, '0');
  const day = String(date.getDate()).padStart(2, '0');
  return `${year}-${month}-${day}`;
}

const root = document.getElementById('app');
root.innerHTML = daytoon.daytoon_boot('', localDate());
document.documentElement.dataset.ready = 'true';

