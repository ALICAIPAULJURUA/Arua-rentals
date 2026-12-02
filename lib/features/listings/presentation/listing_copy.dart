abstract final class ListingCopy {
  static const createTitle = 'Create listing';
  static const editTitle = 'Edit listing';
  static const title = 'Title';
  static const description = 'Description';
  static const category = 'Category';
  static const area = 'Area';
  static const type = 'Listing type';
  static const property = 'Property';
  static const service = 'Service';
  static const price = 'Price in UGX';
  static const priceUnit = 'Price unit';
  static const bedrooms = 'Bedrooms';
  static const bathrooms = 'Bathrooms';
  static const amenities = 'Amenities';
  static const addAmenity = 'Add amenity';
  static const contactPhone = 'Contact phone';
  static const imageUrls = 'Image URLs (one per line)';
  static const chooseImages = 'Choose images from device';
  static const addImages = 'Add images';
  static const addVideo = 'Add video';
  static const removeImage = 'Remove image';
  static const removeVideo = 'Remove video';
  static const removeSelection = 'Remove selected file';
  static const moveImageEarlier = 'Move image earlier';
  static const moveImageLater = 'Move image later';
  static const noImagesSelected = 'No images selected yet.';
  static const currentVideo = 'Current video';
  static const uploadingVideo = 'Uploading video';
  static const cancelUpload = 'Cancel upload';
  static const retryUpload = 'Retry upload';
  static const videoPickerError = 'Unable to open the video picker.';
  static const imageProgressLabel = 'Uploading image';
  static const adminImageUploadNote =
      'Administrators can add image URLs. Device uploads are available to listing owners.';
  static const maxImages = 'A listing can have at most 8 images.';
  static const maxVideo = 'A listing can have at most 1 video.';
  static const imagePickerError = 'Unable to open the image picker.';
  static const videoUploadWarning =
      'The listing was saved, but the video upload failed:';
  static const videoCleanupWarning =
      'Listing saved, but old video cleanup failed:';
  static const imageUploadWarning = 'The listing was saved, but images failed:';
  static const imageCleanupWarning =
      'Listing saved, but old image cleanup failed:';
  static const dragDropHint =
      'On web, you can also drag and drop supported files into this area.';
  static const ownerId = 'Owner user ID';
  static const save = 'Save listing';
  static const cancel = 'Cancel';
  static const confirmDiscardTitle = 'Discard changes?';
  static const confirmDiscardMessage =
      'Your unsaved listing changes will be lost.';
  static const required = 'This field is required.';
  static const invalidPrice = 'Enter a whole-number price greater than zero.';
  static const invalidCount = 'Enter a whole number greater than zero.';
  static const invalidPhone = 'Enter a valid Ugandan phone number.';
  static const invalidOwner = 'Enter the owner user ID.';
  static const created = 'Listing created.';
  static const updated = 'Listing updated.';
  static const providerTitle = 'My listings';
  static const noOwnListings = 'You have not created any listings yet.';
  static const newListing = 'New listing';
  static const edit = 'Edit';
  static const delete = 'Delete';
  static const deleteQuestion = 'Delete this listing?';
  static const deleteWarning = 'This action cannot be undone.';
  static const deleted = 'Listing deleted.';
  static const statusLive = 'Live';
  static const statusPending = 'Pending';
  static const statusApproved = 'Approved';
  static const statusRejected = 'Rejected';
  static const retry = 'Retry';
  static const adminListings = 'Manage listings';
  static const allStatuses = 'All statuses';
  static const searchListings = 'Search listings';
  static const adminCreateApproved =
      'Listings created by an administrator are approved immediately.';
  static const noListings = 'No listings found.';
  static const previousPage = 'Previous';
  static const nextPage = 'Next';
  static const approve = 'Approve';
  static const reject = 'Reject';
  static const approvalQuestion = 'Approve this listing?';
  static const rejectionTitle = 'Reject listing';
  static const rejectionReason = 'Reason for rejection';
  static const rejectionReasonRequired = 'Enter a reason before continuing.';
  static const confirm = 'Confirm';
  static const listingApproved = 'Listing approved.';
  static const listingRejected = 'Listing rejected.';
  static const moderationReason = 'Rejection reason';
  static const imageUrlHelp =
      'Paste public image URLs, or choose images from your device. Up to 8 images total.';
  static const appName = 'Arua City Finder';
  static const searchPublicListings = 'Search homes and local services';
  static const allCategories = 'All';
  static const allAreas = 'All areas';
  static const newest = 'Newest';
  static const priceLowToHigh = 'Price: low to high';
  static const priceHighToLow = 'Price: high to low';
  static const clearFilters = 'Clear filters';
  static const noListingsMatch = 'No listings match your search';
  static const publicListingsError =
      'Unable to load listings. Please try again.';
  static const listingNotAvailable = 'This listing is not available.';
  static const backToHome = 'Back to home';
  static const posted = 'Posted';
  static const call = 'Call';
  static const whatsapp = 'WhatsApp';
  static const chat = 'Chat';
  static const inbox = 'Messages';
  static const chatInboxError = 'Unable to load messages.';
  static const chatInboxPageError = 'Could not load more conversations.';
  static const noChatsTitle = 'No conversations yet';
  static const noChatsMessage =
      'Start a conversation from a listing to find it here.';
  static const chatNoMessagesYet = 'No messages yet';
  static const chatToday = 'Today';
  static const chatYesterday = 'Yesterday';
  static const attachFile = 'Attach a file';
  static const removeAttachment = 'Remove attachment';
  static const downloadAttachment = 'Open attachment';
  static const attachmentUploadProgress = 'Uploading attachment';
  static const attachmentSizeError = 'Choose a file no larger than 20 MiB.';
  static const attachmentTypeError =
      'Choose a supported image or document file.';
  static const attachmentReadError = 'Unable to read the selected file.';
  static const attachmentSendFailed = 'Unable to send the attachment.';
  static const attachmentDownloadFailed = 'Unable to open this attachment.';
  static const attachmentReady = 'Ready to retry';
  static const attachmentAlreadySent =
      'This attachment was already sent and was kept.';
  static const attachmentDeleteFailed =
      'Unable to remove the pending attachment.';
  static const startConversation = 'Start the conversation';
  static const chatRoomError = 'This conversation is not available.';
  static const chatAccountError = 'Unable to load your account for messaging.';
  static const chatMessagesError = 'Unable to load messages.';
  static const chatHistoryRetry = 'Could not load message history. Retry';
  static const loadEarlierMessages = 'Load earlier messages';
  static const loadMoreConversations = 'Load more conversations';
  static const chatReadFailed = 'Unable to update this conversation.';
  static const chatSendFailed = 'Unable to send the message.';
  static const messageFailedRetry = 'Message not sent.';
  static const typeMessage = 'Type a message';
  static const sendingMessage = 'Sending message';
  static const sendMessage = 'Send message';
  static const messageSent = 'Sent';
  static const cannotChatWithSelf = 'You cannot chat with yourself.';
  static const listingDetails = 'Listing details';
  static const bedroomsLabel = 'Bedrooms';
  static const bathroomsLabel = 'Bathrooms';
  static const ratingLabel = 'rating';
  static const noRatingsYet = 'No ratings yet.';
  static const profile = 'Profile';
  static const login = 'Log in';
  static const register = 'Register';
  static const logout = 'Log out';
  static const myListings = 'My listings';
  static const admin = 'Admin';
  static const saveFavorite = 'Save listing';
  static const removeFavorite = 'Remove saved listing';
  static const favorites = 'Favorites';
  static const noFavoritesTitle = 'No saved listings yet';
  static const noFavoritesMessage =
      'Listings you save will appear here for easy access.';
  static const favoritesError = 'Unable to load saved listings.';
  static const favoriteImageUnavailable =
      'A saved listing image is unavailable.';
  static const loadMoreFavoritesFailed = 'Could not load more saved listings.';
  static const favoriteFailed = 'Unable to update saved listings.';
  static const listingUnavailable = 'Listing no longer available';
  static const actionFailed = 'Unable to open this link.';
  static const previewPublicSite = 'Preview public site';
  static const verified = 'Verified';
  static const perMonth = 'month';
  static const perJob = 'job';
  static const perHour = 'hour';
  static const fixedPrice = 'fixed';
  static const failedToSignOut = 'Unable to log out.';
  static const chooseSort = 'Sort listings';
  static const categoryLabel = 'Category';
  static const areaLabel = 'Area';
  static const noImages = 'No images available';
  static const noDescription = 'No description provided.';
  static const pendingApproval = 'Pending approval';
  static const amenityLabel = 'Amenities';
  static const listingRating = 'Listing rating';
  static const goToAdmin = 'Open admin dashboard';
  static const browseListings = 'Browse listings';
  static const imageIndicator = 'Image';
  static const clearSearch = 'Clear search';
  static const details = 'Details';
  static const signInPromptTitle = 'Sign in to continue';
  static const signInPromptMessage =
      'Create an account or log in to use this feature.';
  static const rateListing = 'Rate this listing';
  static const heroHeadline = 'Find a place to call home in Arua';
  static const heroSubtext =
      'Browse trusted rentals and local services, then contact providers directly.';
  static const featuredListings = 'Featured';
  static const latestListings = 'Latest listings';
  static const listWithUsTitle = 'Are you a landlord or provider?';
  static const listWithUsSubtitle =
      'Reach people looking for homes and services in Arua City.';
  static const listWithUsAction = 'List with us';
  static const listAccessPending =
      'Landlord and provider accounts need admin approval.';
  static const roleRequestTitle = 'Request listing access';
  static const roleRequestMessage =
      'Choose an account type. You can create listings after an administrator approves your request.';
  static const requestLandlordRole = 'Request landlord access';
  static const requestProviderRole = 'Request service provider access';
  static const roleRequestSubmitted =
      'Request submitted. You can list after an administrator approves it.';
  static const roleRequestAlreadyPending =
      'Your listing access request is awaiting administrator approval.';
  static const adminClaimRequired =
      'Admin access is not active. Verify the trusted Supabase Auth claim, then sign out and back in.';
  static const superAdminClaimRequired =
      'Super-admin access is not active. Verify app_metadata.super_admin in Supabase Auth, then sign out and back in.';
  static const accountStillLoading =
      'Your account is still loading. Please try again.';
  static const about = 'About';
  static const aboutText =
      'Arua City Finder connects the community with local rentals and services.';
  static const contact = 'Contact';
  static const contactPlaceholder = 'Contact details coming soon';
  static const terms = 'Terms';
  static const termsPlaceholder = 'Terms and policies coming soon';
  static const categoryIconDescription = 'Category';
  static const featuredListingsError =
      'Featured listings are temporarily unavailable.';
  static const all = 'All listings';
  static const fallbackCategory = 'Other';
  static const browseByCategory = 'Browse by category';
}
