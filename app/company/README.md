# repsitechnologies.in

The Repsi Technologies company site: home, products, what we do, contact. Static pages, no API and no database.

```
npm install
npm run dev      # http://localhost:3100
npx eslint . && npx tsc --noEmit && npm run build
```

- Products live in `lib/site.ts`. Only Repsi is available; the others must stay "Coming soon" until they can be bought.
- Contact goes to `EMAIL` in `lib/site.ts`. Change it there when the company has its own address.
- Colours and type follow `app/web/DESIGN.md`.
- Release it as its own project with `app/company` as the root folder. It does not share a release with `app/web`.

## Photos

From Pexels, free for commercial use without credit: https://www.pexels.com/license/. Copied from
`app/web/public/images/gym`, whose README lists each photo's page and photographer. Don't suggest that the people shown
endorse Repsi. `repsi-members.webp` is a picture of the app with demo data.
