# Alexandria data browser

Read-only web UI for the shared Alexandria PostgreSQL (FAB-319). Table list, paging, sorting,
search across columns, and foreign-key navigation (click an FK value to jump to the referenced row;
the detail panel lists tables that reference the selected row). Mockups: `../docs/ui-mockups/`.

    npm install
    DATABASE_URL=postgres://postgres:<password>@localhost:5432/postgres npm start   # http://127.0.0.1:3000
    npm test

Safety: every connection is read-only with a 10 s statement timeout; table and column names come
from the catalog, values are bound parameters; binds to 127.0.0.1 by default (set HOST to change;
there is no auth, so do not expose it).
