export const PUSH_SENDER = Symbol('PushSender');

export type OrderEvent =
  | 'requested'
  | 'accepted'
  | 'declined'
  | 'cancelled'
  | 'completed'
  | 'expired'
  | 'listing_removed';

export interface PushMessage {
  token: string;
  title: string;
  body: string;
  /** For the app, to open the right order. */
  data: { orderId: string; event: OrderEvent };
}

export interface PushSender {
  /** False when nothing would be sent, which saves the work of looking up devices. */
  readonly enabled: boolean;
  send(message: PushMessage): Promise<void>;
}

/** The default until Firebase is set up. */
export class NoPushSender implements PushSender {
  readonly enabled = false;
  async send(): Promise<void> {}
}

type Text = { title: string; body: string };

/** No names, numbers or places: a notification shows on a locked screen. */
const TEXTS: Record<OrderEvent, { ne: Text; en: Text }> = {
  requested: {
    ne: { title: 'नयाँ खरिद अनुरोध', body: 'हेरेर स्वीकार वा अस्वीकार गर्नुहोस्।' },
    en: { title: 'New buy request', body: 'Open it to accept or decline.' },
  },
  accepted: {
    ne: { title: 'अनुरोध स्वीकार भयो', body: 'अब किसानलाई फोन गर्न सक्नुहुन्छ।' },
    en: { title: 'Request accepted', body: 'You can call the farmer now.' },
  },
  declined: {
    ne: { title: 'अनुरोध अस्वीकार भयो', body: 'अरू तरकारी हेर्नुहोस्।' },
    en: { title: 'Request declined', body: 'Have a look at other produce.' },
  },
  cancelled: {
    ne: { title: 'अनुरोध रद्द भयो', body: 'ग्राहकले अनुरोध रद्द गर्नुभयो।' },
    en: { title: 'Request cancelled', body: 'The buyer cancelled the request.' },
  },
  completed: {
    ne: { title: 'कारोबार पूरा भयो', body: 'किसानलाई मूल्याङ्कन गर्नुहोस्।' },
    en: { title: 'Order completed', body: 'Rate the farmer.' },
  },
  expired: {
    ne: { title: 'अनुरोधको म्याद सकियो', body: 'किसानले २४ घण्टाभित्र जवाफ दिनुभएन।' },
    en: { title: 'Request expired', body: 'The farmer did not answer within 24 hours.' },
  },
  listing_removed: {
    ne: { title: 'अनुरोध रद्द भयो', body: 'यो तरकारी सूचीबाट हटाइएको छ।' },
    en: { title: 'Request cancelled', body: 'The listing was removed.' },
  },
};

export function textFor(event: OrderEvent, language: string): Text {
  return TEXTS[event][language === 'en' ? 'en' : 'ne'];
}
