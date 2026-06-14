const storageKey = 'pikafish.admin.token';

export function loadAdminToken(): string {
  return localStorage.getItem(storageKey) ?? '';
}

export function saveAdminToken(token: string): void {
  localStorage.setItem(storageKey, token);
}

export function clearAdminToken(): void {
  localStorage.removeItem(storageKey);
}
