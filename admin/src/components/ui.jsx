import React, { createContext, useCallback, useContext, useState } from 'react';

const ToastCtx = createContext(() => {});
export const useToast = () => useContext(ToastCtx);

export function ToastProvider({ children }) {
  const [toasts, setToasts] = useState([]);
  const push = useCallback((text, kind = 'info') => {
    const id = Math.random().toString(36).slice(2);
    setToasts((t) => [...t, { id, text, kind }]);
    setTimeout(() => setToasts((t) => t.filter((x) => x.id !== id)), 5000);
  }, []);
  return (
    <ToastCtx.Provider value={push}>
      {children}
      <div className="toasts">
        {toasts.map((t) => <div key={t.id} className={`toast ${t.kind}`}>{t.text}</div>)}
      </div>
    </ToastCtx.Provider>
  );
}

const LABEL = {
  placed: 'Placed', confirmed: 'Confirmed', shipped: 'Shipped', delivered: 'Delivered', cancelled: 'Cancelled',
  open: 'Open', assigned: 'Assigned', completed: 'Completed', pending: 'Pending', approved: 'Approved', rejected: 'Rejected',
  paid: 'Paid', bulk: 'Bulk', retail: 'Retail',
};
export const Badge = ({ status }) => <span className={`badge b-${status}`}>{LABEL[status] || status}</span>;

export function Drawer({ open, onClose, title, children }) {
  if (!open) return null;
  return (
    <div className="overlay" onClick={onClose}>
      <aside className="drawer" onClick={(e) => e.stopPropagation()}>
        <header><h3>{title}</h3><button className="icon-btn" onClick={onClose}>✕</button></header>
        <div className="drawer-body">{children}</div>
      </aside>
    </div>
  );
}

export const Empty = ({ children }) => <div className="empty">{children}</div>;
export const Stat = ({ label, value, sub, tone }) => (
  <div className={`stat ${tone || ''}`}><span>{label}</span><strong>{value}</strong>{sub ? <small>{sub}</small> : null}</div>
);
