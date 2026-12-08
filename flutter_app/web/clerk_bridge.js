(() => {
  let ready;

  function loadScript(url, publishableKey) {
    return new Promise((resolve, reject) => {
      const script = document.createElement('script');
      script.src = url;
      script.crossOrigin = 'anonymous';
      if (publishableKey) script.dataset.clerkPublishableKey = publishableKey;
      const timeout = setTimeout(() => {
        script.remove();
        reject(new Error('Clerk script timed out'));
      }, 12000);
      script.onload = () => {
        clearTimeout(timeout);
        resolve();
      };
      script.onerror = () => {
        clearTimeout(timeout);
        script.remove();
        reject(new Error('Clerk script could not load'));
      };
      document.head.append(script);
    });
  }

  async function initialize(publishableKey) {
    const encoded = /^pk_(?:test|live)_([A-Za-z0-9+/=]+)$/.exec(publishableKey)?.[1];
    const domain = encoded ? atob(encoded) : '';
    if (!/^(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+[a-z0-9-]+\$$/i.test(domain)) {
      throw new Error('Invalid Clerk publishable key');
    }
    const frontend = 'https://' + domain.slice(0, -1);
    await loadScript(frontend + '/npm/@clerk/ui@1/dist/ui.browser.js');
    await loadScript(frontend + '/npm/@clerk/clerk-js@6/dist/clerk.browser.js', publishableKey);
    await window.Clerk.load({ ui: { ClerkUI: window.__internal_ClerkUICtor } });
  }

  window.articommClerk = {
    initialize: key => ready ??= initialize(key),
    subscribe(callback) {
      function notify({ session, user }) {
        const account = session?.status === 'active' ? user : null;
        callback(
          account?.id ?? null,
          account?.fullName || account?.username || null,
          account?.primaryEmailAddress?.emailAddress ?? null,
          account?.hasImage ? account.imageUrl : null,
        );
      }
      const unsubscribe = window.Clerk.addListener(notify, { skipInitialEmit: true });
      notify(window.Clerk);
      return unsubscribe;
    },
    mountSignIn(element) {
      Object.assign(element.style, {
        display: 'flex',
        alignItems: 'safe center',
        justifyContent: 'safe center',
        overflow: 'auto',
      });
      const home = new URL('#/home', window.location.href).href;
      window.Clerk.mountSignIn(element, {
        routing: 'virtual',
        fallbackRedirectUrl: home,
        signUpFallbackRedirectUrl: home,
      });
    },
    unmountSignIn: element => window.Clerk.unmountSignIn(element),
    openUserProfile: () => window.Clerk.openUserProfile(),
    getToken: async () => {
      const session = window.Clerk.session;
      return session?.status === 'active' ? await session.getToken() : null;
    },
    signOut: () => window.Clerk.signOut(),
  };
})();
