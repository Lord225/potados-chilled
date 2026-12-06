export function openWorkspace() {
  return new Promise((resolve, reject) => {
    const request = indexedDB.open('potados-studio', 1);
    request.onupgradeneeded = () => request.result.createObjectStore('workspace');
    request.onerror = () => reject(request.error);
    request.onsuccess = () => resolve(request.result);
  });
}

export function loadWorkspace(db) {
  return new Promise((resolve, reject) => {
    const request = db.transaction('workspace').objectStore('workspace').get('local');
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });
}

export function saveWorkspace(db, workspace) {
  return new Promise((resolve, reject) => {
    const transaction = db.transaction('workspace', 'readwrite');
    transaction.objectStore('workspace').put(workspace, 'local');
    transaction.oncomplete = resolve;
    transaction.onabort = () => reject(transaction.error);
  });
}
